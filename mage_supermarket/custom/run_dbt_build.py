"""
BLOCK 2 – chạy dbt build (DF02 – DF13) và ghi metadata cho từng data flow (doc mục 6.6).

  - Trước khi chạy: mỗi data flow -> Running + FLOW_START.
  - dbt build: seed, model, snapshot, test theo đúng thứ tự phụ thuộc (bảng chiều trước, Fact sau).
  - Sau khi chạy: đọc target/run_results.json
      * mỗi data flow -> FLOW_END (Success / Warning) hoặc ERROR (Failed), kèm số dòng và giờ kết thúc thật
      * mỗi dbt test  -> sự kiện DQ_TEST (đạt / cảnh báo / không đạt)
  - dbt lỗi -> đóng lần chạy Failed và dừng pipeline.
"""
import json
import subprocess
from pathlib import Path

from mage_supermarket.utils import etl_metadata as meta

if 'custom' not in globals():
    from mage_ai.data_preparation.decorators import custom
if 'test' not in globals():
    from mage_ai.data_preparation.decorators import test

DBT_DIR = Path('/home/src/dbt_supermarket')

# node dbt -> data flow (meta.data_flow); MAIN_NODE: node quyết định số dòng của data flow
FLOW_OF = {
    'sales_flagged': 2, 'sales_clean': 2, 'stg_reject': 2, 'stg_fix_log': 2,
    'us_holidays': 3, 'dim_date': 3,
    'dim_time': 4,
    'customer_current': 5, 'snap_customer': 5, 'dim_customer': 5,
    'dim_store': 6,
    'product_current': 7, 'snap_product': 7, 'dim_product': 7,
    'dim_channel': 8, 'dim_payment': 9, 'dim_promotion': 10, 'dim_marketing': 11,
    'dim_shopping_mission': 12, 'fact_sales': 13,
}
MAIN_NODE = {2: 'sales_clean', 3: 'dim_date', 4: 'dim_time', 5: 'dim_customer', 6: 'dim_store', 7: 'dim_product',
             8: 'dim_channel', 9: 'dim_payment', 10: 'dim_promotion', 11: 'dim_marketing',
             12: 'dim_shopping_mission', 13: 'fact_sales'}
FLOWS = sorted(MAIN_NODE)


def _timing(result, key):
    t = [x for x in result.get('timing', []) if x.get('name') == 'execute']
    return t[0][key].replace('T', ' ')[:19] if t and t[0].get(key) else None


@custom
def run_dbt(ctx: dict, *args, **kwargs) -> dict:
    run_id, cet = ctx['run_id'], ctx['cet']
    try:
        for f in FLOWS:
            meta.flow_start(run_id, f, cet)

        cmd = ['dbt', 'build', '--project-dir', str(DBT_DIR), '--profiles-dir', str(DBT_DIR),
               '--target', 'docker', '--vars', json.dumps({'etl_run_id': run_id})]
        proc = subprocess.run(cmd, capture_output=True, text=True)
        print('\n'.join(proc.stdout.splitlines()[-30:]))

        results = json.loads((DBT_DIR / 'target' / 'run_results.json').read_text())['results']
        manifest = json.loads((DBT_DIR / 'target' / 'manifest.json').read_text())['nodes']

        flow = {f: {'error': [], 'warn': False, 'end': None, 'rows': None} for f in FLOWS}
        tests = {'pass': 0, 'warn': 0, 'fail': 0}
        for r in results:
            uid = r['unique_id']
            node = manifest.get(uid, {})
            kind, name = uid.split('.')[0], node.get('name', uid.split('.')[-1])
            if kind == 'test':
                parents = [p.split('.')[-1] for p in node.get('depends_on', {}).get('nodes', [])]
                f = next((FLOW_OF[p] for p in reversed(parents) if p in FLOW_OF), None)
                st = {'pass': meta.SUCCESS, 'warn': meta.WARNING}.get(r['status'], meta.FAILED)
                tests['pass' if r['status'] == 'pass' else 'warn' if r['status'] == 'warn' else 'fail'] += 1
                meta.log_event(run_id, meta.DQ_TEST, st, data_flow_id=f, rows=r.get('failures'),
                               message=f"{name}: {r['status']}", event_time=_timing(r, 'completed_at'))
                if f and r['status'] == 'warn':
                    flow[f]['warn'] = True
                elif f and r['status'] in ('fail', 'error'):
                    flow[f]['error'].append(f'test {name}')
                continue
            f = FLOW_OF.get(name)
            if f is None:
                continue
            if r['status'] not in ('success', 'pass'):
                flow[f]['error'].append(f"{name}: {r['status']} {r.get('message') or ''}".strip())
            end = _timing(r, 'completed_at')
            if end and (flow[f]['end'] is None or end > flow[f]['end']):
                flow[f]['end'] = end
            if name == MAIN_NODE[f]:
                flow[f]['rows'] = (r.get('adapter_response') or {}).get('rows_affected')

        for f in FLOWS:
            info = flow[f]
            ok = not info['error']
            meta.flow_end(run_id, f, ok, rows=info['rows'], warning=info['warn'], event_time=info['end'],
                          message='; '.join(info['error'])[:4000] if not ok else f"{MAIN_NODE[f]}: OK")

        if proc.returncode != 0:
            raise RuntimeError(f'dbt build lỗi (mã {proc.returncode}): {proc.stdout[-1500:]}')
        print(f"dbt test: {tests['pass']} đạt, {tests['warn']} cảnh báo, {tests['fail']} không đạt")
        return {**ctx, 'tests': tests, 'has_warning': tests['warn'] > 0}

    except Exception as e:
        meta.fail_run(run_id, e)
        raise


@test
def test_output(output, *args) -> None:
    assert output['tests']['fail'] == 0, f"Có dbt test không đạt: {output['tests']}"

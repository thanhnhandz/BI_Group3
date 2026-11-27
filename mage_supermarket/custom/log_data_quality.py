"""
BLOCK 3 – ghi metadata chất lượng dữ liệu của lần chạy (doc mục 6.4, 6.6).

  - Quy tắc loại (R01 – R04, R06): đếm giao dịch trong stg_reject của lần chạy -> DQ_REJECT.
  - Quy tắc sửa dữ liệu (R05, R08, R09, R10): đếm giao dịch trong stg_fix_log -> DQ_FIX.
  - Quy tắc chuyển đổi (R07, R11, R12, R13) áp dụng cho mọi dòng hợp lệ -> DQ_FIX = số dòng sales_clean.
Mỗi quy tắc đang dùng (rule_status = 'A') đều có 1 sự kiện, kể cả khi 0 dòng, để chứng minh đã kiểm tra.
"""
from mage_supermarket.utils import etl_metadata as meta
from mage_supermarket.utils.stage_helpers import connect

if 'custom' not in globals():
    from mage_ai.data_preparation.decorators import custom
if 'test' not in globals():
    from mage_ai.data_preparation.decorators import test

DF_CLEAN = 2
CONVERSION_RULES = ('R07', 'R11', 'R12', 'R13')


@custom
def log_dq(ctx: dict, *args, **kwargs) -> dict:
    run_id = ctx['run_id']
    try:
        with connect('SQL_DB_STAGE') as conn:
            cur = conn.cursor()
            rejected = dict(cur.execute("""SELECT rule_id, COUNT(DISTINCT transaction_id) FROM dbo.stg_reject
                                           WHERE etl_run_id = ? GROUP BY rule_id""", run_id).fetchall())
            fixed = dict(cur.execute("""SELECT rule_id, COUNT(DISTINCT transaction_id) FROM dbo.stg_fix_log
                                        WHERE etl_run_id = ? GROUP BY rule_id""", run_id).fetchall())
            n_reject = cur.execute('SELECT COUNT(DISTINCT transaction_id) FROM dbo.stg_reject WHERE etl_run_id = ?',
                                   run_id).fetchone()[0]
            n_fixed = cur.execute('SELECT COUNT(DISTINCT transaction_id) FROM dbo.stg_fix_log WHERE etl_run_id = ?',
                                  run_id).fetchone()[0]
            n_clean = cur.execute('SELECT COUNT(*) FROM dbo.sales_clean').fetchone()[0]

        with connect('SQL_DB_DDS') as conn:
            rules = conn.cursor().execute("""SELECT rule_id, rule_name, rule_type, action FROM meta.dq_rule
                                             WHERE rule_status = 'A' AND rule_id <> 'R14' ORDER BY rule_id""").fetchall()

        for rule_id, rule_name, rule_type, action in rules:
            if action == 'R':
                n = rejected.get(rule_id, 0)
                status = meta.SUCCESS if n == 0 else (meta.FAILED if rule_type == 'E' else meta.WARNING)
                meta.log_event(run_id, meta.DQ_REJECT, status, data_flow_id=DF_CLEAN, rule_id=rule_id, rows=n,
                               message=f'{rule_name}: loại {n:,} giao dịch')
            else:
                n = n_clean if rule_id in CONVERSION_RULES else fixed.get(rule_id, 0)
                meta.log_event(run_id, meta.DQ_FIX, meta.SUCCESS, data_flow_id=DF_CLEAN, rule_id=rule_id, rows=n,
                               message=f'{rule_name}: {n:,} giao dịch')
            print(f'  {rule_id} {rule_name}: {n:,}')

        print(f'Tổng: loại {n_reject:,} giao dịch, sửa {n_fixed:,} giao dịch')
        return {**ctx, 'rows_rejected': n_reject, 'rows_fixed': n_fixed}

    except Exception as e:
        meta.fail_run(run_id, e)
        raise


@test
def test_output(output, *args) -> None:
    assert output['rows_rejected'] >= 0 and output['rows_fixed'] >= 0

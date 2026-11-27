"""
BLOCK 5 – đóng lần chạy stage_to_dds: cập nhật meta.etl_run_log (số dòng, trạng thái) + RUN_END.
"""
from mage_supermarket.utils import etl_metadata as meta

if 'custom' not in globals():
    from mage_ai.data_preparation.decorators import custom
if 'test' not in globals():
    from mage_ai.data_preparation.decorators import test


@custom
def end(ctx: dict, *args, **kwargs) -> dict:
    run_id = ctx['run_id']
    try:
        rows_loaded = meta.query('SELECT COUNT(*) FROM dbo.FACT_SALES WHERE etl_run_id = ?', run_id)[0]
        msg = (f"Fact thêm {rows_loaded:,} dòng; loại {ctx['rows_rejected']:,}, sửa {ctx['rows_fixed']:,} giao dịch; "
               f"dbt test {ctx['tests']['pass']} đạt / {ctx['tests']['warn']} cảnh báo; "
               f"đối soát {ctx['reconcile_passed']}/{ctx['reconcile_total']} khớp")
        meta.end_run(run_id, True, rows_read=ctx['rows_read'], rows_loaded=rows_loaded,
                     rows_rejected=ctx['rows_rejected'], rows_fixed=ctx['rows_fixed'],
                     message=msg, warning=ctx.get('has_warning', False))
        print(f'Hoàn tất lần chạy {run_id}: {msg}')
        return {**ctx, 'rows_loaded': rows_loaded, 'status': 'Success'}
    except Exception as e:
        meta.fail_run(run_id, e)
        raise


@test
def test_output(output, *args) -> None:
    assert output['status'] == 'Success'

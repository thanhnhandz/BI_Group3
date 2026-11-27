"""
BLOCK 1 – mở lần chạy package stage_to_dds (package 2): meta.etl_run_log (Running) + RUN_START.
CET = thời điểm bắt đầu package, dùng chung cho mọi data flow của lần chạy (doc mục 6.6).
"""
from mage_supermarket.utils import etl_metadata as meta

if 'custom' not in globals():
    from mage_ai.data_preparation.decorators import custom
if 'test' not in globals():
    from mage_ai.data_preparation.decorators import test

PACKAGE_ID = 2


@custom
def start(*args, **kwargs) -> dict:
    rows_read = meta.query('SELECT COUNT(*) FROM dbo.stg_sales', database='SQL_DB_STAGE')[0]
    if rows_read == 0:
        raise ValueError('stg_sales đang rỗng: chạy pipeline source_to_stage trước.')
    run_id, cet = meta.start_run(PACKAGE_ID, rows_read=rows_read)
    print(f'etl_run_id = {run_id}, CET = {cet}, stg_sales = {rows_read:,} dòng')
    return {'run_id': run_id, 'cet': cet.strftime('%Y-%m-%d %H:%M:%S'), 'rows_read': rows_read}


@test
def test_output(output, *args) -> None:
    assert output['run_id'] > 0

"""
BLOCK 2 – LOAD: nạp dữ liệu vào Supermarket_Stage.dbo.stg_sales  (data flow DF01, package 1)

Các bước (ghi metadata theo doc mục 6.6):
  1. start_run: 1 dòng meta.etl_run_log (Running) + sự kiện RUN_START -> run_id, CET.
  2. flow_start DF01: data_flow Running + FLOW_START.
  3. TRUNCATE stg_sales rồi nạp lại toàn bộ (doc mục 4.3: full reload), gắn cột kiểm toán.
  4. Đếm lại số dòng trong bảng; flow_end + end_run (Success / Failed).
"""
from datetime import datetime
from pathlib import Path

import pandas as pd

from mage_supermarket.utils import etl_metadata as meta
from mage_supermarket.utils.stage_helpers import AUDIT_COLUMNS, STAGE_COLUMNS, connect

if 'data_exporter' not in globals():
    from mage_ai.data_preparation.decorators import data_exporter
if 'test' not in globals():
    from mage_ai.data_preparation.decorators import test

PACKAGE_ID = 1          # meta.package: source_to_stage
DATA_FLOW_ID = 1        # meta.data_flow: load_stg_sales
TARGET = 'dbo.stg_sales'
BATCH_SIZE = 10_000


@data_exporter
def export_data(df: pd.DataFrame, *args, **kwargs) -> dict:
    source_file = Path(kwargs.get('csv_path') or '/home/src/supermarket_large_dataset.csv').name
    run_id, cet = meta.start_run(PACKAGE_ID, source_file, len(df))
    meta.flow_start(run_id, DATA_FLOW_ID, cet)
    print(f'etl_run_id = {run_id}')

    try:
        out = df[STAGE_COLUMNS].copy()
        out['etl_run_id'] = run_id
        out['load_timestamp'] = datetime.now().replace(microsecond=0)
        out['source_file'] = source_file
        cols = STAGE_COLUMNS + AUDIT_COLUMNS

        # pandas NA/NaN -> None để pyodbc ghi thành NULL
        rows = out.astype(object).where(out.notna(), None).values.tolist()

        col_sql = ', '.join(f'[{c}]' for c in cols)
        insert_sql = f'INSERT INTO {TARGET} ({col_sql}) VALUES ({", ".join("?" * len(cols))})'

        with connect('SQL_DB_STAGE') as conn:
            cur = conn.cursor()
            cur.execute(f'TRUNCATE TABLE {TARGET}')
            cur.fast_executemany = True
            for i in range(0, len(rows), BATCH_SIZE):
                cur.executemany(insert_sql, rows[i:i + BATCH_SIZE])
                print(f'  đã nạp {min(i + BATCH_SIZE, len(rows)):,} / {len(rows):,} dòng')
            conn.commit()
            rows_loaded = cur.execute(f'SELECT COUNT(*) FROM {TARGET}').fetchone()[0]

        ok = rows_loaded == len(df)
        msg = (f'Đọc {len(df):,}, nạp {rows_loaded:,} dòng vào {TARGET}' if ok
               else f'Số dòng nạp {rows_loaded} khác số dòng đọc {len(df)}')
        meta.flow_end(run_id, DATA_FLOW_ID, ok, rows=rows_loaded, message=msg)
        meta.end_run(run_id, ok, rows_read=len(df), rows_loaded=rows_loaded, rows_rejected=0, rows_fixed=0,
                     message=msg)
        print(f'Hoàn tất: {msg} – {"Success" if ok else "Failed"}')
        return {'run_id': run_id, 'rows_read': len(df), 'rows_loaded': rows_loaded,
                'status': 'Success' if ok else 'Failed'}

    except Exception as e:
        msg = f'{type(e).__name__}: {e}'
        meta.flow_end(run_id, DATA_FLOW_ID, False, message=msg)
        meta.end_run(run_id, False, message=msg)
        raise


@test
def test_output(output, *args) -> None:
    assert output['status'] == 'Success', f"Nạp Stage thất bại: {output}"
    assert output['rows_loaded'] == output['rows_read'], 'Số dòng nạp khác số dòng đọc'

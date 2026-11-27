"""
BLOCK 1 – EXTRACT: đọc file CSV nguồn và chỉ giữ 78 cột (R14).

Nguyên tắc (Bài 4 – Stage loading): lấy dữ liệu ra nhanh, KHÔNG biến đổi.
  - Không sửa 1.200 dòng lỗi quantity (để dbt sửa theo R05).
  - Không đổi Yes/No thành 1/0, không đổi thang chiết khấu (R07, R11 làm ở dbt).
  - Ô trống -> NULL; chữ "None" trong nguồn được giữ nguyên là chữ "None".
Chỉ chuyển kiểu dữ liệu (số, ngày, giờ) để ghi được vào bảng stg_sales.
"""
from pathlib import Path

import pandas as pd

from mage_supermarket.utils.stage_helpers import FLOAT_COLUMNS, INT_COLUMNS, STAGE_COLUMNS

if 'data_loader' not in globals():
    from mage_ai.data_preparation.decorators import data_loader
if 'test' not in globals():
    from mage_ai.data_preparation.decorators import test

DEFAULT_CSV = '/home/src/supermarket_large_dataset.csv'


@data_loader
def load_data(*args, **kwargs) -> pd.DataFrame:
    csv_path = Path(kwargs.get('csv_path') or DEFAULT_CSV)
    if not csv_path.exists():
        raise FileNotFoundError(f'Không thấy file nguồn: {csv_path}')

    # Kiểm tra đủ 78 cột trước khi đọc (nếu file nguồn đổi cấu trúc thì dừng ngay)
    header = pd.read_csv(csv_path, nrows=0).columns
    missing = [c for c in STAGE_COLUMNS if c not in header]
    if missing:
        raise ValueError(f'File nguồn thiếu {len(missing)} cột: {missing}')

    df = pd.read_csv(
        csv_path,
        usecols=STAGE_COLUMNS,
        dtype=str,                 # đọc tất cả dạng chữ để không làm méo giá trị
        keep_default_na=False,     # giữ nguyên chữ "None", "NA"... như trong nguồn
        na_values=[''],            # chỉ ô trống mới là NULL
    )[STAGE_COLUMNS]

    # Chuyển kiểu để khớp bảng stg_sales; errors='raise' -> giá trị lạ sẽ làm block dừng
    for col in INT_COLUMNS:
        df[col] = pd.to_numeric(df[col], errors='raise').astype('Int64')
    for col in FLOAT_COLUMNS:
        df[col] = pd.to_numeric(df[col], errors='raise')
    df['transaction_date'] = pd.to_datetime(df['transaction_date'], format='%Y-%m-%d').dt.date
    df['transaction_time'] = pd.to_datetime(df['transaction_time'], format='%H:%M:%S').dt.time

    print(f'Đọc {len(df):,} dòng × {df.shape[1]} cột từ {csv_path.name}')
    return df


@test
def test_output(output, *args) -> None:
    assert output is not None, 'Không có dữ liệu'
    assert output.shape[1] == 78, f'Cần 78 cột, nhận {output.shape[1]}'
    assert len(output) > 0, 'File nguồn rỗng'
    assert output['transaction_id'].notna().all(), 'Có transaction_id rỗng'

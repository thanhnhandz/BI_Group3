-- DIM_DATE (doc mục 5.10): đủ 731 ngày liên tục 01/01/2023 – 31/12/2024, không thiếu ngày.
select count(*) as so_ngay, min(full_date) as ngay_dau, max(full_date) as ngay_cuoi
from {{ ref('dim_date') }}
where date_key > 0
having count(*) <> 731 or min(full_date) <> '2023-01-01' or max(full_date) <> '2024-12-31'

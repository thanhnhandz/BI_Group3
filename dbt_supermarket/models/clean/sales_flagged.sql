{#
  DF02 – bước 1 của data firewall (Bài 4: reject / allow / fix; doc mục 3.7).
  Mỗi dòng stg_sales được tính sẵn giá trị sửa theo R05 và gắn quy tắc loại (R01 – R04, R06) nếu vi phạm.
#}
{# Lưu thành TABLE (không dùng view): stg_fix_log đọc bảng này ~20 lần, sales_clean / stg_reject đọc thêm.
   Nếu là view, SQL Server Express phải tính lại hàm cửa sổ trên 120.000 dòng ở mỗi lần đọc -> thiếu bộ nhớ (lỗi 8645). #}
{{ config(materialized='table') }}

with s as (
    select *,
           row_number() over (partition by transaction_id order by load_timestamp) as dup_no      -- R02
    from {{ source('stage', 'stg_sales') }}
),

r05 as (
    select s.*,
           case when quantity <> quantity_sold then 1 else 0 end as is_r05,
           -- hệ số k = sales_revenue / net_sales gốc (chỉ cho dòng lỗi quantity)
           case when quantity <> quantity_sold and net_sales <> 0 then sales_revenue / net_sales else 1.0 end as k
    from s
),

fixed as (
    select r05.*,
           quantity_sold                                                as quantity_fixed,
           case when is_r05 = 1 then sales_revenue else net_sales end   as net_fixed,
           gross_sales * k                                              as gross_fixed,
           discount_amount * k                                          as discount_fixed,
           tax_amount * k                                               as tax_fixed
    from r05
)

select fixed.*,
       case
           when transaction_id is null or customer_id is null
             or store_id is null or product_id is null                         then 'R01'
           when dup_no > 1                                                      then 'R02'
           when transaction_date is null
             or transaction_date not between '2023-01-01' and '2024-12-31'      then 'R03'
           when quantity_sold is null or quantity_sold <= 0                     then 'R04'
           when abs(gross_fixed - discount_fixed - net_fixed) > 0.02
             or abs(net_fixed - cost_of_goods_sold - gross_profit) > 0.02       then 'R06'
       end as reject_rule
from fixed

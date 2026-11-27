{#
  DF02 – nhật ký dòng được SỬA (data firewall: fix). Doc mục 6.4.3.
  Ghi từng giá trị bị sửa cho các quy tắc sửa dữ liệu: R05, R08, R09, R10.
  Các quy tắc chuyển đổi định dạng (R07, R11, R12, R13) áp dụng cho mọi dòng nên chỉ đếm số dòng
  ở meta.event_log (sự kiện DQ_FIX), không ghi từng dòng ở đây.
#}
{{ config(materialized='incremental', incremental_strategy='append') }}

{%- set r09 = ['customer_gender', 'customer_segment', 'store_region', 'store_city', 'store_type',
               'product_name', 'product_department', 'product_category', 'product_subcategory', 'brand',
               'payment_status', 'payment_method', 'sales_channel', 'promotion_type', 'shopping_mission'] -%}
{%- set r10 = ['customer_education', 'customer_occupation', 'customer_membership_status'] -%}

with v as (
    select * from {{ ref('sales_flagged') }} where reject_rule is null
),
multi_sub as (
    select trim(product_subcategory) as sub
    from v group by trim(product_subcategory)
    having count(distinct trim(product_category)) > 1
),

fixes as (
    -- R05: quantity bị phóng đại -> quantity_sold; net_sales -> sales_revenue
    select 'R05' as rule_id, transaction_id, 'quantity' as column_name,
           convert(nvarchar(200), quantity) as old_value, convert(nvarchar(200), quantity_sold) as new_value
    from v where is_r05 = 1
    union all
    select 'R05', transaction_id, 'net_sales',
           convert(nvarchar(200), cast(net_sales as decimal(18,4))),
           convert(nvarchar(200), cast(round(net_fixed, 2) as decimal(18,2)))
    from v where is_r05 = 1

    -- R08: danh mục con trùng tên
    union all
    select 'R08', v.transaction_id, 'product_subcategory', trim(v.product_subcategory),
           trim(v.product_subcategory) + ' (' + trim(v.product_category) + ')'
    from v join multi_sub ms on ms.sub = trim(v.product_subcategory)

    -- R09: có khoảng trắng thừa (so độ dài vì SQL Server bỏ qua khoảng trắng cuối khi so sánh =)
    {% for c in r09 %}
    union all
    select 'R09', transaction_id, '{{ c }}', {{ c }}, trim({{ c }})
    from v where datalength({{ c }}) <> datalength(trim({{ c }}))
    {% endfor %}

    -- R10: thuộc tính mô tả thiếu -> Unknown
    {% for c in r10 %}
    union all
    select 'R10', transaction_id, '{{ c }}', coalesce({{ c }}, 'NULL'), 'Unknown'
    from v where {{ c }} is null or trim({{ c }}) in ('', 'None')
    {% endfor %}
),
mx as ({{ max_key('log_id') }})

select
    cast(mx.max_key + row_number() over (order by f.rule_id, f.transaction_id, f.column_name) as bigint) as log_id,
    cast({{ var('etl_run_id') }} as int)            as etl_run_id,
    cast(f.rule_id as char(3))                      as rule_id,
    cast(f.transaction_id as nvarchar(20))          as transaction_id,
    cast(f.column_name as nvarchar(100))            as column_name,
    cast(f.old_value as nvarchar(200))              as old_value,
    cast(f.new_value as nvarchar(200))              as new_value,
    cast(sysdatetime() as datetime2(0))             as logged_at
from fixes f cross join mx

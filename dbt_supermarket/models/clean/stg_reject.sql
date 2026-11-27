{#
  DF02 – nhật ký dòng bị LOẠI (data firewall: reject). Doc mục 6.4.3.
  Incremental: mỗi lần chạy ghi nối thêm, giữ lịch sử các lần chạy trước.
#}
{{ config(materialized='incremental', incremental_strategy='append') }}

with r as (
    select reject_rule as rule_id, transaction_id,
           case reject_rule
               when 'R01' then 'transaction_id, customer_id, store_id, product_id'
               when 'R02' then 'transaction_id'
               when 'R03' then 'transaction_date'
               when 'R04' then 'quantity_sold'
               when 'R06' then 'net_sales, gross_profit'
           end as column_name,
           case reject_rule
               when 'R03' then convert(nvarchar(200), transaction_date, 23)
               when 'R04' then convert(nvarchar(200), quantity_sold)
               when 'R06' then convert(nvarchar(200), cast(net_fixed as decimal(18,4)))
               else coalesce(transaction_id, 'NULL')
           end as old_value
    from {{ ref('sales_flagged') }}
    where reject_rule is not null
),
mx as ({{ max_key('log_id') }})

select
    cast(mx.max_key + row_number() over (order by r.rule_id, r.transaction_id) as bigint) as log_id,
    cast({{ var('etl_run_id') }} as int)            as etl_run_id,
    cast(r.rule_id as char(3))                      as rule_id,
    cast(r.transaction_id as nvarchar(20))          as transaction_id,
    cast(r.column_name as nvarchar(100))            as column_name,
    cast(r.old_value as nvarchar(200))              as old_value,
    cast(sysdatetime() as datetime2(0))             as logged_at
from r cross join mx

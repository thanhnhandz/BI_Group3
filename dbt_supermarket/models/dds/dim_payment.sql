{# DF09 – DIM_PAYMENT (doc mục 5.5.6). Tổ hợp payment_method × payment_status (tối đa 18). #}
{{ config(materialized='incremental', alias='DIM_PAYMENT', unique_key=['payment_method', 'payment_status']) }}

with src as (
    select distinct payment_method, payment_status from {{ ref('sales_clean') }}
    union select 'Unknown', 'Unknown'
),
e  as ({{ existing_rows('payment_key', ['payment_method', 'payment_status']) }}),
mx as ({{ max_key('payment_key') }})

select
    cast({{ surrogate_key('payment_key', "src.payment_method = 'Unknown'", 'src.payment_method, src.payment_status') }}
         as smallint)                                as payment_key,
    cast(src.payment_method as nvarchar(30))         as payment_method,
    cast(src.payment_status as nvarchar(20))         as payment_status,
    cast(case when src.payment_status = 'Completed' then 1 else 0 end as tinyint) as is_completed,
    {{ dim_audit_columns() }}
from src
cross join mx
{{ join_existing(['payment_method', 'payment_status']) }}

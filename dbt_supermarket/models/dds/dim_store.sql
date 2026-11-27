{#
  DF06 – DIM_STORE (doc mục 5.5.4). SCD loại 1: UPSERT theo store_id, ghi đè thuộc tính.
#}
{{ config(materialized='incremental', alias='DIM_STORE', unique_key='store_id') }}

with src as (
    select store_id,
           max(store_region) as store_region, max(store_city) as store_city, max(store_area_type) as store_area_type,
           max(store_type) as store_type, max(store_age_years) as store_age_years,
           max(number_of_checkout_counters) as number_of_checkout_counters,
           max(number_of_self_checkout_counters) as number_of_self_checkout_counters,
           max(store_operational_status) as store_operational_status
    from {{ ref('sales_clean') }}
    group by store_id
    union all
    select 'Unknown', 'Unknown', 'Unknown', 'Unknown', 'Unknown', null, null, null, 'Unknown'
),
e  as ({{ existing_rows('store_key', ['store_id']) }}),
mx as ({{ max_key('store_key') }})

select
    cast({{ surrogate_key('store_key', "src.store_id = 'Unknown'", 'src.store_id') }} as int) as store_key,
    cast(src.store_id as nvarchar(20)) as store_id,
    src.store_region, src.store_city, src.store_area_type, src.store_type, src.store_age_years,
    src.number_of_checkout_counters, src.number_of_self_checkout_counters, src.store_operational_status,
    {{ dim_audit_columns() }}
from src
cross join mx
{{ join_existing(['store_id']) }}

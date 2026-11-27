{#
  DF04 – DIM_TIME (doc mục 5.5.6). time_key = giờ 0 – 23 (khóa tự nhiên), buổi suy ra từ giờ.
  UPSERT theo time_key.
#}
{{ config(materialized='incremental', alias='DIM_TIME', unique_key='time_key') }}

with src as (
    select cast(shopping_hour as smallint) as time_key, shopping_hour, max(shopping_period) as shopping_period
    from {{ ref('sales_clean') }}
    group by shopping_hour
    union all
    select cast(-1 as smallint), null, 'Unknown'
),
e as ({{ existing_rows('time_key', ['time_key']) }})

select src.time_key, src.shopping_hour, cast(src.shopping_period as nvarchar(20)) as shopping_period,
       {{ dim_audit_columns() }}
from src
left join e on e.time_key = src.time_key

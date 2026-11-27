{# DF08 – DIM_CHANNEL (doc mục 5.5.6). BR15: Mobile App, Website, Home Delivery là online. #}
{{ config(materialized='incremental', alias='DIM_CHANNEL', unique_key='sales_channel') }}

with src as (
    select distinct sales_channel from {{ ref('sales_clean') }}
    union select 'Unknown'
),
e  as ({{ existing_rows('channel_key', ['sales_channel']) }}),
mx as ({{ max_key('channel_key') }})

select
    cast({{ surrogate_key('channel_key', "src.sales_channel = 'Unknown'", 'src.sales_channel') }} as smallint) as channel_key,
    cast(src.sales_channel as nvarchar(30)) as sales_channel,
    cast(case when src.sales_channel in ('Mobile App', 'Website', 'Home Delivery') then 1 else 0 end as tinyint) as is_online,
    cast(case when src.sales_channel = 'Unknown' then 'Unknown'
              when src.sales_channel in ('Mobile App', 'Website', 'Home Delivery') then 'Online'
              else 'Offline' end as nvarchar(10))                       as channel_group,
    {{ dim_audit_columns() }}
from src
cross join mx
{{ join_existing(['sales_channel']) }}

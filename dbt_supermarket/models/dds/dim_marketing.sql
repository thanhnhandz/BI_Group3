{# DF11 – DIM_MARKETING (doc mục 5.5.6). Tổ hợp marketing_channel × campaign_response (tối đa 32). #}
{{ config(materialized='incremental', alias='DIM_MARKETING', unique_key=['marketing_channel', 'campaign_response']) }}

with src as (
    select distinct marketing_channel, campaign_response from {{ ref('sales_clean') }}
    union select 'Unknown', 'Unknown'
),
e  as ({{ existing_rows('marketing_key', ['marketing_channel', 'campaign_response']) }}),
mx as ({{ max_key('marketing_key') }})

select
    cast({{ surrogate_key('marketing_key', "src.marketing_channel = 'Unknown'",
                          'src.marketing_channel, src.campaign_response') }} as smallint) as marketing_key,
    cast(src.marketing_channel as nvarchar(30))      as marketing_channel,
    cast(src.campaign_response as nvarchar(30))      as campaign_response,
    {{ dim_audit_columns() }}
from src
cross join mx
{{ join_existing(['marketing_channel', 'campaign_response']) }}

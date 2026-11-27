{# DF12 – DIM_SHOPPING_MISSION (doc mục 5.5.6). #}
{{ config(materialized='incremental', alias='DIM_SHOPPING_MISSION', unique_key='shopping_mission') }}

with src as (
    select distinct shopping_mission from {{ ref('sales_clean') }}
    union select 'Unknown'
),
e  as ({{ existing_rows('mission_key', ['shopping_mission']) }}),
mx as ({{ max_key('mission_key') }})

select
    cast({{ surrogate_key('mission_key', "src.shopping_mission = 'Unknown'", 'src.shopping_mission') }} as smallint)
                                                 as mission_key,
    cast(src.shopping_mission as nvarchar(50))   as shopping_mission,
    {{ dim_audit_columns() }}
from src
cross join mx
{{ join_existing(['shopping_mission']) }}

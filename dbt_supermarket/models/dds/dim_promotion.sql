{# DF10 – DIM_PROMOTION (doc mục 5.5.6). Tổ hợp promotion_type × coupon_used; promotion_active suy ra từ loại. #}
{{ config(materialized='incremental', alias='DIM_PROMOTION', unique_key=['promotion_type', 'coupon_used']) }}

with src as (
    select distinct promotion_type, coupon_used from {{ ref('sales_clean') }}
    union select 'Unknown', cast(0 as tinyint)
),
e  as ({{ existing_rows('promotion_key', ['promotion_type', 'coupon_used']) }}),
mx as ({{ max_key('promotion_key') }})

select
    cast({{ surrogate_key('promotion_key', "src.promotion_type = 'Unknown'", 'src.promotion_type, src.coupon_used') }}
         as smallint)                                as promotion_key,
    cast(case when src.promotion_type in ('No Promotion', 'Unknown') then 0 else 1 end as tinyint) as promotion_active,
    cast(src.promotion_type as nvarchar(50))         as promotion_type,
    cast(src.coupon_used as tinyint)                 as coupon_used,
    {{ dim_audit_columns() }}
from src
cross join mx
{{ join_existing(['promotion_type', 'coupon_used']) }}

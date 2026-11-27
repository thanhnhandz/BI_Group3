{#
  DF07 – DIM_PRODUCT (doc mục 5.5.5, 5.7).
  - SCD2: unit_cost, regular_price, discount_percent, product_status (từ snapshot).
  - SCD1: mô tả, phân cấp (R08), nhóm phân tích (R13) – ghi đè trên mọi phiên bản.
#}
{{ config(materialized='incremental', alias='DIM_PRODUCT', unique_key=['product_id', 'effective_date']) }}

with snap as (
    select product_id, unit_cost, regular_price, discount_percent, product_status, discount_band, is_high_discount,
           dbt_valid_from, dbt_valid_to,
           row_number() over (partition by product_id order by dbt_valid_from) as version_no
    from {{ ref('snap_product') }}
),
cur as (select * from {{ ref('product_current') }}),

src as (
    select
        s.product_id,
        cast(case when s.version_no = 1 then '1900-01-01' else cast(s.dbt_valid_from as date) end as date) as effective_date,
        cast(coalesce(cast(s.dbt_valid_to as date), '9999-12-31') as date)  as expiry_date,
        cast(case when s.dbt_valid_to is null then 1 else 0 end as tinyint)  as is_current,
        -- SCD1
        c.product_name, c.brand, c.brand_type, c.product_type, c.product_segment, c.country_of_origin,
        c.product_department, c.product_category, c.product_subcategory,
        c.price_gap_vs_competitor, c.price_gap_band,
        -- SCD2 (+ nhóm suy ra từ chiết khấu của chính phiên bản)
        s.unit_cost, s.regular_price, s.discount_percent, s.product_status, s.discount_band, s.is_high_discount
    from snap s
    join cur c on c.product_id = s.product_id
    union all
    select 'Unknown', '1900-01-01', '9999-12-31', 1, 'Unknown', 'Unknown', 'Unknown', 'Unknown', 'Unknown', 'Unknown',
           'Unknown', 'Unknown', 'Unknown', null, 'Unknown', null, null, null, 'Unknown', 'Unknown', null
),
e  as ({{ existing_rows('product_key', ['product_id', 'effective_date']) }}),
mx as ({{ max_key('product_key') }})

select
    cast({{ surrogate_key('product_key', "src.product_id = 'Unknown'", 'src.product_id, src.effective_date') }} as int)
                                         as product_key,
    cast(src.product_id as nvarchar(20)) as product_id,
    src.effective_date, src.expiry_date, src.is_current,
    src.product_name, src.brand, src.brand_type, src.product_type, src.product_segment, src.country_of_origin,
    src.product_department, src.product_category, src.product_subcategory,
    src.unit_cost, src.regular_price, src.discount_percent, src.product_status,
    src.discount_band, src.is_high_discount, src.price_gap_vs_competitor, src.price_gap_band,
    {{ dim_audit_columns() }}
from src
cross join mx
{{ join_existing(['product_id', 'effective_date']) }}

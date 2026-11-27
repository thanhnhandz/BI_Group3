{#
  Thuộc tính hiện tại của mỗi sản phẩm – nguồn cho snapshot SCD2 và DIM_PRODUCT (DF07).
  Thuộc tính sản phẩm cố định theo product_id (doc mục 3.4) nên MAX = giá trị duy nhất.
#}
select
    product_id,
    max(product_name)            as product_name,
    max(brand)                   as brand,
    max(brand_type)              as brand_type,
    max(product_type)            as product_type,
    max(product_segment)         as product_segment,
    max(country_of_origin)       as country_of_origin,
    max(product_department)      as product_department,
    max(product_category)        as product_category,
    max(product_subcategory)     as product_subcategory,
    max(unit_cost)               as unit_cost,
    max(regular_price)           as regular_price,
    max(discount_percent)        as discount_percent,
    max(product_status)          as product_status,
    max(discount_band)           as discount_band,
    max(is_high_discount)        as is_high_discount,
    max(price_gap_vs_competitor) as price_gap_vs_competitor,
    max(price_gap_band)          as price_gap_band
from {{ ref('sales_clean') }}
group by product_id

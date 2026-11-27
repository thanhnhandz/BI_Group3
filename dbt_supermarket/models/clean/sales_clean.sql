{#
  DF02 – bước 2: dữ liệu hợp lệ đã làm sạch (doc mục 3.7, quy tắc R05, R07 – R13).
  Là nguồn chung cho mọi bảng chiều và FACT_SALES.
#}
{%- set yes_no = ['is_weekend', 'promotion_active', 'coupon_used', 'return_flag', 'complaint_flag',
                  'loyalty_program_member'] -%}
{%- set r10 = ['customer_education', 'customer_occupation', 'customer_membership_status'] -%}

with v as (
    select * from {{ ref('sales_flagged') }} where reject_rule is null
),

multi_sub as (          -- R08: tên danh mục con xuất hiện ở nhiều danh mục
    select trim(product_subcategory) as sub
    from v
    group by trim(product_subcategory)
    having count(distinct trim(product_category)) > 1
)

select
    -- định danh, thời gian (R09: cắt khoảng trắng)
    trim(v.transaction_id)                              as transaction_id,
    trim(v.customer_id)                                 as customer_id,
    trim(v.store_id)                                    as store_id,
    trim(v.product_id)                                  as product_id,
    v.transaction_date,
    v.transaction_time,
    cast(v.shopping_hour as smallint)                   as shopping_hour,
    trim(v.shopping_period)                             as shopping_period,
    trim(v.season)                                      as season,

    -- khách hàng (R10 – gán Unknown cho ô trống hoặc chữ "None")
    cast(v.customer_age as tinyint)                     as customer_age,
    case when v.customer_age < 25 then '18-24' when v.customer_age < 35 then '25-34'
         when v.customer_age < 45 then '35-44' when v.customer_age < 55 then '45-54'
         when v.customer_age < 65 then '55-64' else '65+' end                         as age_group,   -- R13 / BR13
    trim(v.customer_gender)                             as customer_gender,
    trim(v.customer_marital_status)                     as customer_marital_status,
    {% for c in r10 -%}
    cast(case when v.{{ c }} is null or trim(v.{{ c }}) in ('', 'None') then 'Unknown'
              else trim(v.{{ c }}) end as nvarchar(30))  as {{ c }},
    {% endfor -%}
    cast(v.household_size as tinyint)                   as household_size,
    cast(v.number_of_children as tinyint)               as number_of_children,
    trim(v.customer_area_type)                          as customer_area_type,
    trim(v.customer_region)                             as customer_region,
    trim(v.customer_segment)                            as customer_segment,
    trim(v.membership_tier)                             as membership_tier,
    cast(v.customer_since_year as smallint)             as customer_since_year,

    -- cửa hàng
    trim(v.store_region)                                as store_region,
    trim(v.store_city)                                  as store_city,
    trim(v.store_type)                                  as store_type,
    trim(v.store_area_type)                             as store_area_type,
    cast(v.store_age_years as tinyint)                  as store_age_years,
    cast(v.number_of_checkout_counters as tinyint)      as number_of_checkout_counters,
    cast(v.number_of_self_checkout_counters as tinyint) as number_of_self_checkout_counters,
    trim(v.store_operational_status)                    as store_operational_status,

    -- sản phẩm (R07, R08, R13)
    trim(v.product_name)                                as product_name,
    trim(v.product_department)                          as product_department,
    trim(v.product_category)                            as product_category,
    cast(case when ms.sub is not null
              then trim(v.product_subcategory) + ' (' + trim(v.product_category) + ')'
              else trim(v.product_subcategory) end as nvarchar(80))                as product_subcategory,
    trim(v.brand)                                       as brand,
    trim(v.brand_type)                                  as brand_type,
    trim(v.product_type)                                as product_type,
    trim(v.product_segment)                             as product_segment,
    trim(v.country_of_origin)                           as country_of_origin,
    trim(v.product_status)                              as product_status,
    cast(round(v.unit_cost, 2) as decimal(18,2))        as unit_cost,
    cast(round(v.regular_price, 2) as decimal(18,2))    as regular_price,
    cast(v.discount_percent / 100.0 as decimal(5,4))    as discount_percent,                  -- R07: thang 0 – 1
    cast(case when v.discount_percent = 0 then '0%' when v.discount_percent <= 10 then '5-10%'
              when v.discount_percent <= 20 then '15-20%' when v.discount_percent <= 30 then '25-30%'
              else '40-50%' end as nvarchar(10))         as discount_band,                     -- BR07
    cast(case when v.discount_percent >= 30 then 1 else 0 end as tinyint) as is_high_discount, -- BR08
    cast(round(v.price_difference_from_competitor, 2) as decimal(8,2)) as price_gap_vs_competitor,
    cast(case when v.price_difference_from_competitor < -1 then N'Rẻ hơn đối thủ'
              when v.price_difference_from_competitor > 1 then N'Đắt hơn đối thủ'
              else N'Tương đương' end as nvarchar(30))   as price_gap_band,                    -- mục 5.5.5

    -- độ đo sau R05 (DECIMAL(18,2), doc mục 5.4)
    cast(v.quantity_fixed as smallint)                  as quantity_sold,
    cast(round(v.gross_fixed, 2) as decimal(18,2))      as gross_sales,
    cast(round(v.discount_fixed, 2) as decimal(18,2))   as discount_amount,
    cast(round(v.net_fixed, 2) as decimal(18,2))        as net_sales,
    cast(round(v.tax_fixed, 2) as decimal(18,2))        as tax_amount,
    cast(round(v.cost_of_goods_sold, 2) as decimal(18,2)) as cost_of_goods_sold,
    cast(round(v.net_fixed, 2) - round(v.cost_of_goods_sold, 2) as decimal(18,2)) as gross_profit,   -- BR03
    cast(v.return_quantity as smallint)                 as return_quantity,
    cast(round(v.checkout_wait_time_minutes, 2) as decimal(6,2)) as checkout_wait_minutes,
    cast(v.is_r05 as tinyint)                           as is_quantity_fixed,

    -- bối cảnh giao dịch (R11, R12)
    trim(v.payment_status)                              as payment_status,
    cast(case when trim(v.payment_status) = 'Completed' then 1 else 0 end as tinyint) as is_completed,   -- R12
    trim(v.payment_method)                              as payment_method,
    trim(v.sales_channel)                               as sales_channel,
    trim(v.promotion_type)                              as promotion_type,
    trim(v.marketing_channel)                           as marketing_channel,
    trim(v.campaign_response)                           as campaign_response,
    trim(v.shopping_mission)                            as shopping_mission,
    coalesce(trim(v.complaint_category), 'None')        as complaint_category,
    {% for c in yes_no -%}
    cast(case when trim(v.{{ c }}) = 'Yes' then 1 else 0 end as tinyint) as {{ c }},     -- R11
    {% endfor %}

    -- kiểm toán
    v.etl_run_id                                        as stage_run_id,
    cast({{ var('etl_run_id') }} as int)                as etl_run_id
from v
left join multi_sub ms on ms.sub = trim(v.product_subcategory)

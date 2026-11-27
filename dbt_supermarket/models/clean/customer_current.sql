{#
  Thuộc tính hiện tại của mỗi khách hàng – nguồn cho snapshot SCD2 và DIM_CUSTOMER (DF05).
  Doc mục 5.5.3: lấy giá trị KHÔNG trống của từng cột; chỉ còn Unknown khi mọi dòng của khách đều trống.
#}
{%- set text_cols = ['age_group', 'customer_gender', 'customer_marital_status', 'customer_education',
                     'customer_occupation', 'customer_area_type', 'customer_region', 'customer_segment',
                     'membership_tier', 'customer_membership_status'] -%}

select
    customer_id,
    max(customer_age)            as customer_age,
    {% for c in text_cols -%}
    coalesce(max(case when {{ c }} <> 'Unknown' then {{ c }} end), 'Unknown') as {{ c }},
    {% endfor -%}
    max(household_size)          as household_size,
    max(number_of_children)      as number_of_children,
    max(customer_since_year)     as customer_since_year,
    max(loyalty_program_member)  as loyalty_program_member
from {{ ref('sales_clean') }}
group by customer_id

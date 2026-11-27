{#
  DF05 – DIM_CUSTOMER (doc mục 5.5.3, 5.7).
  - Thuộc tính SCD2 (phân khúc, hội viên) lấy từ snapshot -> mỗi lần đổi là một phiên bản (customer_key mới).
  - Thuộc tính SCD1 (nhân khẩu, địa bàn, thâm niên) lấy giá trị hiện tại -> ghi đè trên mọi phiên bản.
  - Phiên bản đầu tiên có hiệu lực từ 1900-01-01 để giao dịch quá khứ tra được khóa.
#}
{{ config(materialized='incremental', alias='DIM_CUSTOMER', unique_key=['customer_id', 'effective_date']) }}

with snap as (
    select customer_id, customer_segment, membership_tier, customer_membership_status, loyalty_program_member,
           dbt_valid_from, dbt_valid_to,
           row_number() over (partition by customer_id order by dbt_valid_from) as version_no
    from {{ ref('snap_customer') }}
),
cur as (select * from {{ ref('customer_current') }}),

src as (
    select
        s.customer_id,
        cast(case when s.version_no = 1 then '1900-01-01' else cast(s.dbt_valid_from as date) end as date) as effective_date,
        cast(coalesce(cast(s.dbt_valid_to as date), '9999-12-31') as date)  as expiry_date,
        cast(case when s.dbt_valid_to is null then 1 else 0 end as tinyint)  as is_current,
        -- SCD1
        c.customer_age, c.age_group, c.customer_gender, c.customer_marital_status, c.customer_education,
        c.customer_occupation, c.household_size, c.number_of_children, c.customer_area_type, c.customer_region,
        c.customer_since_year,
        -- SCD2
        s.customer_segment, s.membership_tier, s.customer_membership_status, s.loyalty_program_member
    from snap s
    join cur c on c.customer_id = s.customer_id
    union all
    select 'Unknown', '1900-01-01', '9999-12-31', 1, null, 'Unknown', 'Unknown', 'Unknown', 'Unknown', 'Unknown',
           null, null, 'Unknown', 'Unknown', null, 'Unknown', 'Unknown', 'Unknown', null
),
e  as ({{ existing_rows('customer_key', ['customer_id', 'effective_date']) }}),
mx as ({{ max_key('customer_key') }})

select
    cast({{ surrogate_key('customer_key', "src.customer_id = 'Unknown'", 'src.customer_id, src.effective_date') }} as int)
                                         as customer_key,
    cast(src.customer_id as nvarchar(20)) as customer_id,
    src.effective_date, src.expiry_date, src.is_current,
    src.customer_age, cast(src.age_group as nvarchar(10)) as age_group,
    src.customer_gender, src.customer_marital_status, src.customer_education, src.customer_occupation,
    src.household_size, src.number_of_children, src.customer_area_type, src.customer_region, src.customer_since_year,
    src.customer_segment, src.membership_tier, src.customer_membership_status, src.loyalty_program_member,
    {{ dim_audit_columns() }}
from src
cross join mx
{{ join_existing(['customer_id', 'effective_date']) }}

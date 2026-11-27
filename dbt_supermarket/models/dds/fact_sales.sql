{#
  DF13 – FACT_SALES (doc mục 5.4, 5.9). Grain: 1 dòng = 1 giao dịch.
  - Insert-only: chỉ thêm transaction_id chưa có -> chạy lại không nhân đôi (mục 4.6).
  - Tra khóa chiều; SCD2 lấy phiên bản có transaction_date trong [effective_date, expiry_date];
    tra hụt -> -1 (thành viên Unknown).
  - sales_key: khóa đại diện = khóa lớn nhất hiện có + ROW_NUMBER; transaction_id là chiều thoái hóa, UNIQUE.
#}
{{ config(
    materialized='incremental',
    alias='FACT_SALES',
    incremental_strategy='append',
    post_hook=["IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'UX_FACT_SALES_transaction_id')
                CREATE UNIQUE INDEX UX_FACT_SALES_transaction_id ON {{ this }} (transaction_id)"]
) }}

with c as (
    select * from {{ ref('sales_clean') }} s
    {% if is_incremental() %}
    where not exists (select 1 from {{ this }} f where f.transaction_id = s.transaction_id)
    {% endif %}
),
mx as ({{ max_key('sales_key') }})

select
    cast(mx.max_key + row_number() over (order by c.transaction_date, c.transaction_time, c.transaction_id) as bigint)
                                                           as sales_key,
    coalesce(d.date_key, -1)                               as date_key,
    cast(coalesce(t.time_key, -1) as smallint)             as time_key,
    coalesce(cu.customer_key, -1)                          as customer_key,
    coalesce(st.store_key, -1)                             as store_key,
    coalesce(p.product_key, -1)                            as product_key,
    cast(coalesce(ch.channel_key, -1) as smallint)         as channel_key,
    cast(coalesce(pa.payment_key, -1) as smallint)         as payment_key,
    cast(coalesce(pr.promotion_key, -1) as smallint)       as promotion_key,
    cast(coalesce(mk.marketing_key, -1) as smallint)       as marketing_key,
    cast(coalesce(ms.mission_key, -1) as smallint)         as mission_key,
    cast(c.transaction_id as varchar(20))                  as transaction_id,
    -- độ đo
    c.quantity_sold, c.gross_sales, c.discount_amount, c.net_sales, c.tax_amount, c.cost_of_goods_sold,
    c.gross_profit, c.return_quantity, c.checkout_wait_minutes,
    -- cờ
    c.is_completed,
    cast(case when c.gross_profit < 0 then 1 else 0 end as tinyint) as is_loss_making,      -- BR09
    c.return_flag, c.complaint_flag,
    cast(c.complaint_category as nvarchar(50))             as complaint_category,
    -- kiểm toán
    cast({{ var('etl_run_id') }} as int)                   as etl_run_id,
    cast(sysdatetime() as datetime2(0))                    as load_date
from c
cross join mx
left join {{ ref('dim_date') }}  d  on d.date_key = year(c.transaction_date) * 10000 + month(c.transaction_date) * 100
                                                  + day(c.transaction_date)
left join {{ ref('dim_time') }}  t  on t.time_key = c.shopping_hour
left join {{ ref('dim_customer') }} cu on cu.customer_id = c.customer_id
                                      and c.transaction_date between cu.effective_date and cu.expiry_date
left join {{ ref('dim_store') }} st on st.store_id = c.store_id
left join {{ ref('dim_product') }} p on p.product_id = c.product_id
                                    and c.transaction_date between p.effective_date and p.expiry_date
left join {{ ref('dim_channel') }} ch on ch.sales_channel = c.sales_channel
left join {{ ref('dim_payment') }} pa on pa.payment_method = c.payment_method and pa.payment_status = c.payment_status
left join {{ ref('dim_promotion') }} pr on pr.promotion_type = c.promotion_type and pr.coupon_used = c.coupon_used
left join {{ ref('dim_marketing') }} mk on mk.marketing_channel = c.marketing_channel
                                       and mk.campaign_response = c.campaign_response
left join {{ ref('dim_shopping_mission') }} ms on ms.shopping_mission = c.shopping_mission

-- Cảnh báo (W): giao dịch tra hụt khóa chiều và phải dùng thành viên Unknown (-1). Không làm dừng pipeline.
{{ config(severity='warn') }}
select transaction_id
from {{ ref('fact_sales') }}
where -1 in (date_key, time_key, customer_key, store_key, product_key,
             channel_key, payment_key, promotion_key, marketing_key, mission_key)

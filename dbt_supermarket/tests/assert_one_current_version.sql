-- SCD2 (doc mục 5.10 – Tính duy nhất): mỗi khóa tự nhiên có đúng một phiên bản is_current = 1.
select 'DIM_CUSTOMER' as bang, customer_id as nk, sum(is_current) as so_phien_ban_hien_hanh
from {{ ref('dim_customer') }}
group by customer_id
having sum(is_current) <> 1
union all
select 'DIM_PRODUCT', product_id, sum(is_current)
from {{ ref('dim_product') }}
group by product_id
having sum(is_current) <> 1

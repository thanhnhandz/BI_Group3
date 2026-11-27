-- Đối soát (doc mục 5.10): FACT_SALES phải có cùng số dòng và cùng tổng tiền với sales_clean.
-- Test trả về dòng nào = có lệch = test FAIL.
with f as (
    select count(*) as n,
           sum(case when is_completed = 1 then net_sales end)    as ns,
           sum(case when is_completed = 1 then gross_profit end) as gp,
           sum(is_completed)                                     as orders
    from {{ ref('fact_sales') }}
),
c as (
    select count(*) as n,
           sum(case when is_completed = 1 then net_sales end)    as ns,
           sum(case when is_completed = 1 then gross_profit end) as gp,
           sum(is_completed)                                     as orders
    from {{ ref('sales_clean') }}
)
select f.n as fact_rows, c.n as clean_rows, f.ns as fact_net_sales, c.ns as clean_net_sales,
       f.gp as fact_gross_profit, c.gp as clean_gross_profit, f.orders as fact_orders, c.orders as clean_orders
from f cross join c
where f.n <> c.n or abs(f.ns - c.ns) > 0.01 or abs(f.gp - c.gp) > 0.01 or f.orders <> c.orders

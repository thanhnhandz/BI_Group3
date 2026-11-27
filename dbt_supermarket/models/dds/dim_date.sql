{#
  DF03 – DIM_DATE (doc mục 5.5.2). Sinh đủ 731 ngày 01/01/2023 – 31/12/2024, kể cả ngày không có giao dịch.
  - date_key = yyyymmdd (khóa có nghĩa – ngoại lệ có chủ ý, mục 5.5.2) nên dựng lại toàn bộ không làm đổi khóa.
  - Ngày lễ theo lịch Mỹ (seed us_holidays), KHÔNG dùng cờ lễ của nguồn (gán ngẫu nhiên, mục 3.5).
  - day_of_week: 0 = Monday (1900-01-01 là thứ Hai) – không phụ thuộc cài đặt ngôn ngữ của SQL Server.
#}
{{ config(materialized='table', alias='DIM_DATE') }}

with digits as (
    select n from (values (0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) as t(n)
),
days as (
    select dateadd(day, a.n + 10 * b.n + 100 * c.n, cast('2023-01-01' as date)) as d
    from digits a cross join digits b cross join digits c
    where a.n + 10 * b.n + 100 * c.n <= datediff(day, '2023-01-01', '2024-12-31')
),
base as (
    select d, datediff(day, '19000101', d) % 7 as dow0 from days
)

select
    cast(year(d) * 10000 + month(d) * 100 + day(d) as int)            as date_key,
    d                                                                   as full_date,
    cast(day(d) as tinyint)                                             as day_of_month,
    cast(dow0 as tinyint)                                               as day_of_week,
    cast(case dow0 when 0 then 'Monday' when 1 then 'Tuesday' when 2 then 'Wednesday'
                   when 3 then 'Thursday' when 4 then 'Friday' when 5 then 'Saturday'
                   else 'Sunday' end as nvarchar(10))                   as day_name,
    cast(datepart(iso_week, d) as tinyint)                              as week_number,
    cast(year(dateadd(day, 3 - dow0, d)) as smallint)                   as iso_year,   -- năm của thứ Năm trong tuần ISO
    cast(month(d) as tinyint)                                           as [month],
    cast(case month(d) when 1 then 'January' when 2 then 'February' when 3 then 'March'
                       when 4 then 'April' when 5 then 'May' when 6 then 'June' when 7 then 'July'
                       when 8 then 'August' when 9 then 'September' when 10 then 'October'
                       when 11 then 'November' else 'December' end as nvarchar(10)) as month_name,
    cast(convert(char(7), d, 126) as char(7))                           as year_month,
    cast(datepart(quarter, d) as tinyint)                               as [quarter],
    cast(year(d) as smallint)                                           as [year],
    cast(case when dow0 >= 5 then 1 else 0 end as tinyint)              as is_weekend,
    cast(case when h.holiday_name is not null then 1 else 0 end as tinyint) as is_holiday,
    cast(coalesce(h.holiday_name, 'None') as nvarchar(30))              as holiday_name,
    cast(case when month(d) in (12, 1, 2) then 'Winter' when month(d) in (3, 4, 5) then 'Spring'
              when month(d) in (6, 7, 8) then 'Summer' else 'Autumn' end as nvarchar(10)) as season,
    -- cùng ngày năm trước (29/02/2024 -> 28/02/2023 do DATEADD); ngoài phạm vi bảng -> NULL
    cast(case when dateadd(year, -1, d) >= '2023-01-01'
              then year(dateadd(year, -1, d)) * 10000 + month(dateadd(year, -1, d)) * 100 + day(dateadd(year, -1, d))
         end as int)                                                    as prev_year_date_key,
    cast({{ var('etl_run_id') }} as int)                                as etl_run_id,
    cast(sysdatetime() as datetime2(0))                                 as load_date
from base
left join {{ ref('us_holidays') }} h on cast(h.holiday_date as date) = base.d

union all   -- thành viên Unknown (mục 5.5.1)
select -1, null, null, null, 'Unknown', null, null, null, 'Unknown', 'Unknown', null, null, null, null,
       'Unknown', 'Unknown', null, cast({{ var('etl_run_id') }} as int), cast(sysdatetime() as datetime2(0))

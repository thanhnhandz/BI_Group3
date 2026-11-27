{#
  Khóa chính (PK) và khóa ngoại (FK) cho Star Schema (doc mục 5.4: FACT_SALES.date_key FK → DIM_DATE, ...).

  dbt không tự tạo ràng buộc, và SQL Server không cho xóa / dựng lại bảng chiều đang bị khóa ngoại trỏ tới.
  Vì vậy (chạy tự động trong mỗi lần dbt build, khai báo ở dbt_project.yml):
    - on-run-start : drop_fact_fks()        – gỡ các FK của FACT_SALES
    - on-run-end   : add_star_constraints() – tạo PK cho 10 bảng chiều + FACT_SALES (nếu chưa có),
                                             tạo lại 10 FK từ FACT_SALES tới 10 bảng chiều (WITH CHECK)
  Nhờ đó Database Diagram của SSMS vẽ được hình ngôi sao, và CSDL tự chặn khóa ngoại mồ côi.
#}

{% macro drop_fact_fks() %}
USE [{{ target.database }}];
DECLARE @sql NVARCHAR(MAX) = N'';
SELECT @sql += N'ALTER TABLE dbo.FACT_SALES DROP CONSTRAINT ' + QUOTENAME(name) + N'; '
FROM sys.foreign_keys
WHERE parent_object_id = OBJECT_ID('dbo.FACT_SALES');
IF @sql <> N'' EXEC (@sql);
{% endmacro %}


{% macro add_star_constraints() %}
USE [{{ target.database }}];
{%- set dims = [
    ('DIM_DATE', 'date_key', 'int'), ('DIM_TIME', 'time_key', 'smallint'),
    ('DIM_CUSTOMER', 'customer_key', 'int'), ('DIM_STORE', 'store_key', 'int'),
    ('DIM_PRODUCT', 'product_key', 'int'), ('DIM_CHANNEL', 'channel_key', 'smallint'),
    ('DIM_PAYMENT', 'payment_key', 'smallint'), ('DIM_PROMOTION', 'promotion_key', 'smallint'),
    ('DIM_MARKETING', 'marketing_key', 'smallint'), ('DIM_SHOPPING_MISSION', 'mission_key', 'smallint'),
] -%}
{%- for t, k, ty in dims + [('FACT_SALES', 'sales_key', 'bigint')] %}
IF OBJECT_ID('dbo.{{ t }}') IS NOT NULL AND OBJECT_ID('dbo.PK_{{ t }}') IS NULL
BEGIN
    EXEC ('ALTER TABLE dbo.{{ t }} ALTER COLUMN {{ k }} {{ ty }} NOT NULL');
    EXEC ('ALTER TABLE dbo.{{ t }} ADD CONSTRAINT PK_{{ t }} PRIMARY KEY ({{ k }})');
END;
{%- endfor %}
{%- for t, k, ty in dims %}
IF OBJECT_ID('dbo.FACT_SALES') IS NOT NULL AND OBJECT_ID('dbo.{{ t }}') IS NOT NULL
   AND OBJECT_ID('dbo.FK_FACT_SALES_{{ t }}') IS NULL
    EXEC ('ALTER TABLE dbo.FACT_SALES WITH CHECK ADD CONSTRAINT FK_FACT_SALES_{{ t }}
           FOREIGN KEY ({{ k }}) REFERENCES dbo.{{ t }} ({{ k }})');
{%- endfor %}
{% endmacro %}

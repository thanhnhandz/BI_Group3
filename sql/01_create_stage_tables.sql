/* =====================================================================
   01 – TẠO BẢNG STAGE
   Chạy bằng etl_user hoặc tài khoản Windows. Chạy lại được nhiều lần.
   Bảng nhật ký ETL (meta.etl_run_log, meta.event_log) nằm ở sql/03.

   Nguyên tắc thiết kế Stage (Bài 4 – Stage loading; doc mục 4.3):
     - Cấu trúc giống nguồn, giữ NGUYÊN giá trị nguồn, chưa làm sạch
       (1.200 dòng lỗi quantity vẫn được nạp; sửa ở bước dbt theo R05).
     - Không khóa chính, không index, không ràng buộc -> dữ liệu xấu vẫn nạp vào
       được để quy trình chất lượng dữ liệu phát hiện và báo cáo.
     - Cột số thực dùng FLOAT để giữ đúng giá trị như trong CSV;
       làm tròn DECIMAL(18,2) ở bước dbt khi nạp DDS (doc mục 5.4).
     - Mỗi lần chạy: xóa sạch rồi nạp lại toàn bộ (doc mục 4.3, bảng vùng lưu trữ).
     - Chỉ 78 cột theo từ điển dữ liệu mục 3.3 (quy tắc R14).
   ===================================================================== */

USE Supermarket_Stage;
GO

IF OBJECT_ID('dbo.stg_sales', 'U') IS NOT NULL DROP TABLE dbo.stg_sales;
GO

CREATE TABLE dbo.stg_sales (
    -- Định danh và thời gian (19 cột)
    transaction_id                   NVARCHAR(20)  NULL,
    customer_id                      NVARCHAR(20)  NULL,
    store_id                         NVARCHAR(20)  NULL,
    product_id                       NVARCHAR(20)  NULL,
    transaction_date                 DATE          NULL,
    transaction_time                 TIME(0)       NULL,
    shopping_hour                    TINYINT       NULL,
    shopping_period                  NVARCHAR(30)  NULL,
    day_of_week                      TINYINT       NULL,
    day_name                         NVARCHAR(20)  NULL,
    week_number                      TINYINT       NULL,
    [month]                          TINYINT       NULL,
    month_name                       NVARCHAR(20)  NULL,
    [quarter]                        TINYINT       NULL,
    [year]                           SMALLINT      NULL,
    is_weekend                       NVARCHAR(10)  NULL,
    is_holiday                       NVARCHAR(10)  NULL,
    holiday_name                     NVARCHAR(50)  NULL,
    season                           NVARCHAR(20)  NULL,

    -- Khách hàng (14 cột)
    customer_age                     TINYINT       NULL,
    customer_gender                  NVARCHAR(20)  NULL,
    customer_marital_status          NVARCHAR(20)  NULL,
    customer_education               NVARCHAR(30)  NULL,
    customer_occupation              NVARCHAR(30)  NULL,
    household_size                   TINYINT       NULL,
    number_of_children               TINYINT       NULL,
    customer_area_type               NVARCHAR(20)  NULL,
    customer_region                  NVARCHAR(20)  NULL,
    customer_segment                 NVARCHAR(50)  NULL,
    membership_tier                  NVARCHAR(20)  NULL,
    customer_membership_status       NVARCHAR(20)  NULL,
    loyalty_program_member           NVARCHAR(10)  NULL,
    customer_since_year              SMALLINT      NULL,

    -- Cửa hàng (8 cột)
    store_region                     NVARCHAR(20)  NULL,
    store_city                       NVARCHAR(30)  NULL,
    store_type                       NVARCHAR(50)  NULL,
    store_area_type                  NVARCHAR(20)  NULL,
    store_age_years                  TINYINT       NULL,
    number_of_checkout_counters      TINYINT       NULL,
    number_of_self_checkout_counters TINYINT       NULL,
    store_operational_status         NVARCHAR(50)  NULL,

    -- Sản phẩm (14 cột)
    product_name                     NVARCHAR(50)  NULL,
    product_department               NVARCHAR(50)  NULL,
    product_category                 NVARCHAR(50)  NULL,
    product_subcategory              NVARCHAR(80)  NULL,
    brand                            NVARCHAR(30)  NULL,
    brand_type                       NVARCHAR(30)  NULL,
    product_type                     NVARCHAR(30)  NULL,
    product_segment                  NVARCHAR(20)  NULL,
    country_of_origin                NVARCHAR(30)  NULL,
    product_status                   NVARCHAR(30)  NULL,
    unit_cost                        FLOAT         NULL,
    regular_price                    FLOAT         NULL,
    discount_percent                 SMALLINT      NULL,   -- thang 0 – 100 như nguồn (R07 đổi ở dbt)
    price_difference_from_competitor FLOAT         NULL,

    -- Giá trị và bối cảnh giao dịch (23 cột)
    quantity                         SMALLINT      NULL,   -- có 1.200 dòng bị phóng đại (R05 sửa ở dbt)
    quantity_sold                    SMALLINT      NULL,
    gross_sales                      FLOAT         NULL,
    discount_amount                  FLOAT         NULL,
    net_sales                        FLOAT         NULL,
    sales_revenue                    FLOAT         NULL,
    tax_amount                       FLOAT         NULL,
    cost_of_goods_sold               FLOAT         NULL,
    gross_profit                     FLOAT         NULL,
    payment_status                   NVARCHAR(20)  NULL,
    payment_method                   NVARCHAR(30)  NULL,
    sales_channel                    NVARCHAR(30)  NULL,
    promotion_active                 NVARCHAR(10)  NULL,
    promotion_type                   NVARCHAR(50)  NULL,
    coupon_used                      NVARCHAR(10)  NULL,
    marketing_channel                NVARCHAR(30)  NULL,
    campaign_response                NVARCHAR(30)  NULL,
    shopping_mission                 NVARCHAR(50)  NULL,
    return_flag                      NVARCHAR(10)  NULL,
    return_quantity                  SMALLINT      NULL,
    complaint_flag                   NVARCHAR(10)  NULL,
    complaint_category               NVARCHAR(50)  NULL,
    checkout_wait_time_minutes       FLOAT         NULL,

    -- Cột kiểm toán (không thuộc 78 cột nguồn)
    etl_run_id                       INT           NULL,   -- liên kết Supermarket_DDS.meta.etl_run_log
    load_timestamp                   DATETIME2(0)  NULL,
    source_file                      NVARCHAR(260) NULL
);
GO

SELECT 'stg_sales' AS bang, COUNT(*) AS so_cot
FROM Supermarket_Stage.INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = 'stg_sales';

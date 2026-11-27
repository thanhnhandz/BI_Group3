/* =====================================================================
   03 – METADATA CHO QUY TRÌNH ETL VÀ KIỂM TOÁN (doc mục 6)
   CSDL Supermarket_DDS, schema meta. Chạy lại được nhiều lần:
   bảng chỉ tạo khi chưa có, dữ liệu danh mục được MERGE (thêm / cập nhật).

   ETL process metadata : meta.package, meta.data_flow, meta.status      (mục 6.3)
   Data quality metadata: meta.dq_rule                                   (mục 6.4)
   Audit metadata       : meta.etl_run_log, meta.event_type, meta.event_log (mục 6.5)
   ===================================================================== */
USE Supermarket_DDS;
GO
IF SCHEMA_ID('meta') IS NULL EXEC('CREATE SCHEMA meta');
GO

/* ---------- 6.3.3 meta.status --------------------------------------- */
IF OBJECT_ID('meta.status', 'U') IS NULL
CREATE TABLE meta.status (
    status_id   TINYINT       NOT NULL PRIMARY KEY,
    status_name NVARCHAR(20)  NOT NULL,
    description NVARCHAR(200) NULL
);
GO
MERGE meta.status AS t
USING (VALUES
    (0, N'Not run', N'Data flow chưa chạy lần nào'),
    (1, N'Success', N'Chạy thành công'),
    (2, N'Failed',  N'Lỗi, dừng pipeline; LSET không đổi'),
    (3, N'Running', N'Đang chạy'),
    (4, N'Warning', N'Thành công nhưng có quy tắc loại W bị vi phạm')
) AS s (status_id, status_name, description) ON t.status_id = s.status_id
WHEN MATCHED THEN UPDATE SET status_name = s.status_name, description = s.description
WHEN NOT MATCHED THEN INSERT VALUES (s.status_id, s.status_name, s.description);
GO

/* ---------- 6.3.1 meta.package -------------------------------------- */
IF OBJECT_ID('meta.package', 'U') IS NULL
CREATE TABLE meta.package (
    package_id   INT           NOT NULL PRIMARY KEY,
    package_name NVARCHAR(100) NOT NULL UNIQUE,
    description  NVARCHAR(500) NULL,
    tool         NVARCHAR(50)  NULL,
    schedule     NVARCHAR(100) NULL,
    is_active    BIT           NOT NULL DEFAULT 1
);
GO
MERGE meta.package AS t
USING (VALUES
    (1, N'source_to_stage', N'Nạp supermarket_large_dataset.csv (78 cột) vào Supermarket_Stage.dbo.stg_sales',
        N'Mage.ai', N'Theo lô, chạy thủ công', 1),
    (2, N'stage_to_dds', N'Làm sạch Stage (R01 – R13) và nạp Star Schema vào Supermarket_DDS',
        N'Mage.ai + dbt', N'Theo lô, chạy thủ công sau source_to_stage', 1)
) AS s (package_id, package_name, description, tool, schedule, is_active) ON t.package_id = s.package_id
WHEN MATCHED THEN UPDATE SET package_name = s.package_name, description = s.description,
                             tool = s.tool, schedule = s.schedule, is_active = s.is_active
WHEN NOT MATCHED THEN INSERT VALUES (s.package_id, s.package_name, s.description, s.tool, s.schedule, s.is_active);
GO

/* ---------- 6.5.1 meta.etl_run_log ---------------------------------- */
IF OBJECT_ID('meta.etl_run_log', 'U') IS NULL
CREATE TABLE meta.etl_run_log (
    run_id        INT IDENTITY(1,1) PRIMARY KEY,
    package_id    INT            NOT NULL REFERENCES meta.package (package_id),
    start_time    DATETIME2(0)   NOT NULL,
    end_time      DATETIME2(0)   NULL,
    source_file   NVARCHAR(260)  NULL,
    rows_read     INT            NULL,
    rows_loaded   INT            NULL,
    rows_rejected INT            NULL,
    rows_fixed    INT            NULL,
    status_id     TINYINT        NOT NULL REFERENCES meta.status (status_id),
    triggered_by  NVARCHAR(100)  NULL DEFAULT SUSER_SNAME(),
    message       NVARCHAR(4000) NULL
);
GO

/* Chuyển các lần chạy cũ từ dbo.etl_run_log (giai đoạn Source -> Staging) sang meta, giữ nguyên run_id */
IF OBJECT_ID('dbo.etl_run_log', 'U') IS NOT NULL
BEGIN
    SET IDENTITY_INSERT meta.etl_run_log ON;
    INSERT INTO meta.etl_run_log (run_id, package_id, start_time, end_time, source_file, rows_read, rows_loaded,
                                  rows_rejected, rows_fixed, status_id, triggered_by, message)
    SELECT o.run_id, 1, o.start_time, o.end_time, o.source_file, o.rows_read, o.rows_loaded,
           o.rows_rejected, o.rows_fixed,
           CASE o.status WHEN 'Success' THEN 1 WHEN 'Failed' THEN 2 WHEN 'Running' THEN 3 ELSE 0 END,
           N'etl_user', o.message
    FROM dbo.etl_run_log o
    WHERE NOT EXISTS (SELECT 1 FROM meta.etl_run_log m WHERE m.run_id = o.run_id);
    SET IDENTITY_INSERT meta.etl_run_log OFF;
    DROP TABLE dbo.etl_run_log;
END
GO

/* ---------- 6.3.2 meta.data_flow ------------------------------------ */
IF OBJECT_ID('meta.data_flow', 'U') IS NULL
CREATE TABLE meta.data_flow (
    data_flow_id   INT            NOT NULL PRIMARY KEY,
    data_flow_name NVARCHAR(100)  NOT NULL UNIQUE,     -- = tên block Mage.ai hoặc model dbt
    package_id     INT            NOT NULL REFERENCES meta.package (package_id),
    step_order     TINYINT        NOT NULL,
    source_object  NVARCHAR(200)  NULL,
    target_object  NVARCHAR(200)  NULL,
    load_type      NVARCHAR(30)   NULL,                -- Full / Upsert / SCD2 / Insert-only / Check
    transformation NVARCHAR(500)  NULL,
    LSET           DATETIME2(0)   NULL,                -- Last Successful Extraction Time
    CET            DATETIME2(0)   NULL,                -- Current Extraction Time
    status_id      TINYINT        NOT NULL DEFAULT 0 REFERENCES meta.status (status_id),
    last_run_id    INT            NULL REFERENCES meta.etl_run_log (run_id)
);
GO
MERGE meta.data_flow AS t
USING (VALUES
 ( 1, N'load_stg_sales',      1,  1, N'supermarket_large_dataset.csv', N'Supermarket_Stage.dbo.stg_sales',
      N'Full', N'Chọn 78 cột (R14), giữ nguyên giá trị nguồn'),
 ( 2, N'clean_sales',          2,  1, N'Supermarket_Stage.dbo.stg_sales',
      N'Supermarket_Stage.dbo.sales_clean, stg_reject, stg_fix_log', N'Full', N'R01 – R13'),
 ( 3, N'dim_date',             2,  2, N'Script lịch 01/01/2023 – 31/12/2024', N'Supermarket_DDS.dbo.DIM_DATE',
      N'Full', N'Lịch lễ Mỹ, iso_year, prev_year_date_key'),
 ( 4, N'dim_time',             2,  3, N'sales_clean', N'Supermarket_DDS.dbo.DIM_TIME', N'Upsert', N'Giờ → buổi'),
 ( 5, N'dim_customer',         2,  4, N'sales_clean', N'Supermarket_DDS.dbo.DIM_CUSTOMER', N'SCD2',
      N'Lấy giá trị không trống, R10, R13; SCD2 phân khúc / hội viên'),
 ( 6, N'dim_store',            2,  5, N'sales_clean', N'Supermarket_DDS.dbo.DIM_STORE', N'Upsert', N'SCD1, R09'),
 ( 7, N'dim_product',          2,  6, N'sales_clean', N'Supermarket_DDS.dbo.DIM_PRODUCT', N'SCD2',
      N'R07, R08, R13; SCD2 giá và chiết khấu'),
 ( 8, N'dim_channel',          2,  7, N'sales_clean', N'Supermarket_DDS.dbo.DIM_CHANNEL', N'Upsert', N'BR15'),
 ( 9, N'dim_payment',          2,  8, N'sales_clean', N'Supermarket_DDS.dbo.DIM_PAYMENT', N'Upsert', N'R12'),
 (10, N'dim_promotion',        2,  9, N'sales_clean', N'Supermarket_DDS.dbo.DIM_PROMOTION', N'Upsert', N'R11'),
 (11, N'dim_marketing',        2, 10, N'sales_clean', N'Supermarket_DDS.dbo.DIM_MARKETING', N'Upsert', NULL),
 (12, N'dim_shopping_mission', 2, 11, N'sales_clean', N'Supermarket_DDS.dbo.DIM_SHOPPING_MISSION', N'Upsert', NULL),
 (13, N'fact_sales',           2, 12, N'sales_clean, DIM_*', N'Supermarket_DDS.dbo.FACT_SALES', N'Insert-only',
      N'Tra khóa chiều (−1 khi hụt); R12; BR09'),
 (14, N'reconcile_dds',        2, 13, N'FACT_SALES, sales_clean', N'meta.event_log', N'Check', N'Đối soát mục 5.10')
) AS s (data_flow_id, data_flow_name, package_id, step_order, source_object, target_object, load_type, transformation)
ON t.data_flow_id = s.data_flow_id
WHEN MATCHED THEN UPDATE SET data_flow_name = s.data_flow_name, package_id = s.package_id, step_order = s.step_order,
     source_object = s.source_object, target_object = s.target_object, load_type = s.load_type,
     transformation = s.transformation
WHEN NOT MATCHED THEN INSERT (data_flow_id, data_flow_name, package_id, step_order, source_object, target_object,
                              load_type, transformation)
     VALUES (s.data_flow_id, s.data_flow_name, s.package_id, s.step_order, s.source_object, s.target_object,
             s.load_type, s.transformation);
GO

/* ---------- 6.4.1 meta.dq_rule -------------------------------------- */
IF OBJECT_ID('meta.dq_rule', 'U') IS NULL
CREATE TABLE meta.dq_rule (
    rule_id       CHAR(3)        NOT NULL PRIMARY KEY,
    rule_name     NVARCHAR(200)  NOT NULL,
    rule_type     CHAR(1)        NOT NULL CHECK (rule_type IN ('E', 'W')),
    rule_category CHAR(1)        NOT NULL CHECK (rule_category IN ('I', 'C')),
    risk_level    TINYINT        NOT NULL CHECK (risk_level BETWEEN 1 AND 5),
    action        CHAR(1)        NOT NULL CHECK (action IN ('R', 'A', 'F')),
    rule_status   CHAR(1)        NOT NULL DEFAULT 'A' CHECK (rule_status IN ('A', 'D')),
    target_column NVARCHAR(200)  NULL,
    description   NVARCHAR(1000) NULL
);
GO
MERGE meta.dq_rule AS t
USING (VALUES
 ('R01', N'Khóa không được rỗng',                          'E','I',5,'R', N'transaction_id, customer_id, store_id, product_id', NULL),
 ('R02', N'Không trùng transaction_id',                    'E','I',5,'R', N'transaction_id', N'Giữ dòng đầu tiên, loại các dòng trùng'),
 ('R03', N'Ngày nằm trong 01/01/2023 – 31/12/2024',        'E','I',4,'R', N'transaction_date', NULL),
 ('R04', N'quantity_sold > 0',                             'E','I',4,'R', N'quantity_sold', NULL),
 ('R05', N'Sửa quantity bị phóng đại',                     'E','C',5,'F', N'quantity, gross_sales, discount_amount, net_sales, tax_amount',
         N'quantity = quantity_sold; net_sales = sales_revenue; các cột tiền nhân hệ số k = sales_revenue / net_sales gốc'),
 ('R06', N'Công thức tiền khớp sau R05 (sai số ≤ 0,02)',   'E','C',5,'R', N'net_sales, gross_profit', NULL),
 ('R07', N'Đổi chiết khấu sang thang 0 – 1',               'W','I',2,'F', N'discount_percent', N'Quy tắc chuyển đổi: chỉ đếm số dòng, không ghi stg_fix_log'),
 ('R08', N'Danh mục con trùng tên ghi kèm danh mục',       'W','C',2,'F', N'product_subcategory', N'Dạng "Subcategory (Category)"'),
 ('R09', N'Cắt khoảng trắng đầu / cuối chuỗi',             'W','I',1,'F', N'Các cột chữ', NULL),
 ('R10', N'Thuộc tính mô tả thiếu gán Unknown',            'W','I',2,'F', N'customer_education, customer_occupation, customer_membership_status',
         N'Ô trống hoặc chữ "None"'),
 ('R11', N'Cờ Yes/No chuyển thành 1/0',                    'W','I',1,'F', N'is_weekend, promotion_active, coupon_used, return_flag, complaint_flag, loyalty_program_member',
         N'Quy tắc chuyển đổi: chỉ đếm số dòng, không ghi stg_fix_log'),
 ('R12', N'Tạo is_completed từ payment_status',            'W','I',3,'F', N'payment_status', N'Quy tắc chuyển đổi: chỉ đếm số dòng'),
 ('R13', N'Tạo cột nhóm (tuổi, chiết khấu, chênh giá)',    'W','I',1,'F', N'customer_age, discount_percent, price_difference_from_competitor',
         N'Quy tắc chuyển đổi: chỉ đếm số dòng'),
 ('R14', N'Không nạp các cột không nhất quán',             'W','C',3,'R', N'basket_id, employee_id, promotion_id, campaign_id, …',
         N'Áp dụng ở bước Source -> Staging (chọn 78 cột)')
) AS s (rule_id, rule_name, rule_type, rule_category, risk_level, action, target_column, description)
ON t.rule_id = s.rule_id
WHEN MATCHED THEN UPDATE SET rule_name = s.rule_name, rule_type = s.rule_type, rule_category = s.rule_category,
     risk_level = s.risk_level, action = s.action, target_column = s.target_column, description = s.description
WHEN NOT MATCHED THEN INSERT (rule_id, rule_name, rule_type, rule_category, risk_level, action, target_column, description)
     VALUES (s.rule_id, s.rule_name, s.rule_type, s.rule_category, s.risk_level, s.action, s.target_column, s.description);
GO

/* ---------- 6.5.2 meta.event_type ----------------------------------- */
IF OBJECT_ID('meta.event_type', 'U') IS NULL
CREATE TABLE meta.event_type (
    event_type_id   TINYINT       NOT NULL PRIMARY KEY,
    event_type_name NVARCHAR(30)  NOT NULL UNIQUE,
    description     NVARCHAR(200) NULL
);
GO
MERGE meta.event_type AS t
USING (VALUES
    ( 1, N'RUN_START',     N'Bắt đầu một lần chạy package'),
    ( 2, N'RUN_END',       N'Kết thúc lần chạy'),
    ( 3, N'FLOW_START',    N'Bắt đầu một data flow'),
    ( 4, N'FLOW_END',      N'Kết thúc data flow, kèm số dòng'),
    ( 5, N'DQ_REJECT',     N'Dòng bị loại theo một quy tắc'),
    ( 6, N'DQ_FIX',        N'Dòng được sửa theo một quy tắc'),
    ( 7, N'DQ_TEST',       N'Kết quả một dbt test (đạt / không đạt)'),
    ( 8, N'RECONCILE',     N'Kết quả một phép đối soát ở mục 5.10'),
    ( 9, N'ERROR',         N'Lỗi làm dừng data flow'),
    (10, N'MANUAL_CHANGE', N'Sửa dữ liệu hoặc metadata thủ công')
) AS s (event_type_id, event_type_name, description) ON t.event_type_id = s.event_type_id
WHEN MATCHED THEN UPDATE SET event_type_name = s.event_type_name, description = s.description
WHEN NOT MATCHED THEN INSERT VALUES (s.event_type_id, s.event_type_name, s.description);
GO

/* ---------- 6.5.3 meta.event_log ------------------------------------ */
IF OBJECT_ID('meta.event_log', 'U') IS NULL
CREATE TABLE meta.event_log (
    event_id      BIGINT IDENTITY(1,1) PRIMARY KEY,
    run_id        INT            NOT NULL REFERENCES meta.etl_run_log (run_id),
    event_type_id TINYINT        NOT NULL REFERENCES meta.event_type (event_type_id),
    data_flow_id  INT            NULL REFERENCES meta.data_flow (data_flow_id),
    rule_id       CHAR(3)        NULL REFERENCES meta.dq_rule (rule_id),
    event_time    DATETIME2(0)   NOT NULL DEFAULT SYSDATETIME(),
    rows_affected INT            NULL,
    status_id     TINYINT        NOT NULL REFERENCES meta.status (status_id),
    message       NVARCHAR(4000) NULL,
    executed_by   NVARCHAR(100)  NULL DEFAULT SUSER_SNAME()
);
GO

/* ---------- Kiểm tra --------------------------------------------------- */
SELECT 'package' AS bang, COUNT(*) AS so_dong FROM meta.package
UNION ALL SELECT 'data_flow',   COUNT(*) FROM meta.data_flow
UNION ALL SELECT 'status',      COUNT(*) FROM meta.status
UNION ALL SELECT 'dq_rule',     COUNT(*) FROM meta.dq_rule
UNION ALL SELECT 'event_type',  COUNT(*) FROM meta.event_type
UNION ALL SELECT 'etl_run_log', COUNT(*) FROM meta.etl_run_log
UNION ALL SELECT 'event_log',   COUNT(*) FROM meta.event_log;

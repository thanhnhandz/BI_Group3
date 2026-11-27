/* =====================================================================
   02 – KIỂM TRA STAGE SAU KHI NẠP (chạy sau pipeline Mage.ai source_to_stage)
   Mỗi dòng kết quả: kiểm tra gì, doc ghi bao nhiêu, Stage có bao nhiêu, khớp không.
   Stage giữ NGUYÊN giá trị nguồn, nên các số ở đây là số TRƯỚC khi làm sạch
   (vd doanh thu 10.454.215,92 là số gốc ở doc mục 3.6, chưa sửa R05).
   ===================================================================== */
USE Supermarket_Stage;
GO
SET NOCOUNT ON;

DECLARE @kq TABLE (stt INT IDENTITY, kiem_tra NVARCHAR(200), muc_doc NVARCHAR(20),
                   doc_ghi NVARCHAR(50), stage_co NVARCHAR(50));

-- 1. Quy mô
INSERT @kq SELECT N'Số dòng', '3.1', '120000', CAST(COUNT(*) AS NVARCHAR) FROM dbo.stg_sales;
INSERT @kq SELECT N'Số cột nguồn (không tính 3 cột kiểm toán)', '3.3', '78',
       CAST(COUNT(*) - 3 AS NVARCHAR) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = 'stg_sales';
INSERT @kq SELECT N'transaction_id khác nhau', '3.1', '120000',
       CAST(COUNT(DISTINCT transaction_id) AS NVARCHAR) FROM dbo.stg_sales;
INSERT @kq SELECT N'Ngày đầu', '3.1', '2023-01-01', CONVERT(NVARCHAR, MIN(transaction_date), 23) FROM dbo.stg_sales;
INSERT @kq SELECT N'Ngày cuối', '3.1', '2024-12-30', CONVERT(NVARCHAR, MAX(transaction_date), 23) FROM dbo.stg_sales;
INSERT @kq SELECT N'Số cửa hàng / sản phẩm / khách', '3.1', '200 / 5000 / 75799',
       CONCAT(COUNT(DISTINCT store_id), ' / ', COUNT(DISTINCT product_id), ' / ', COUNT(DISTINCT customer_id))
FROM dbo.stg_sales;

-- 2. Trạng thái thanh toán
INSERT @kq SELECT N'Completed / Pending / Failed', '3.1', '113931 / 3633 / 2436',
       CONCAT(SUM(CASE WHEN payment_status = 'Completed' THEN 1 ELSE 0 END), ' / ',
              SUM(CASE WHEN payment_status = 'Pending'   THEN 1 ELSE 0 END), ' / ',
              SUM(CASE WHEN payment_status = 'Failed'    THEN 1 ELSE 0 END))
FROM dbo.stg_sales;

-- 3. Giá trị tiền giữ nguyên nguồn (chưa sửa R05)
INSERT @kq SELECT N'SUM(net_sales) gốc, mọi trạng thái', '3.6', '10454215.92',
       CAST(CAST(SUM(net_sales) AS DECIMAL(18,2)) AS NVARCHAR) FROM dbo.stg_sales;
INSERT @kq SELECT N'Dòng quantity <> quantity_sold (sẽ sửa ở R05)', '3.5', '1200',
       CAST(SUM(CASE WHEN quantity <> quantity_sold THEN 1 ELSE 0 END) AS NVARCHAR) FROM dbo.stg_sales;
INSERT @kq SELECT N'Dòng gross_profit âm (mọi trạng thái)', '3.5', '7651',
       CAST(SUM(CASE WHEN gross_profit < 0 THEN 1 ELSE 0 END) AS NVARCHAR) FROM dbo.stg_sales;
INSERT @kq SELECT N'Các mức discount_percent (thang 0 – 100)', '3.3', '9',
       CAST(COUNT(DISTINCT discount_percent) AS NVARCHAR) FROM dbo.stg_sales;

-- 4. Giá trị thiếu (R10 sẽ xử lý ở dbt): ô trống = NULL, chữ 'None' giữ nguyên
INSERT @kq SELECT N'customer_education thiếu (NULL + ''None'')', 'R10', '8291',
       CAST(SUM(CASE WHEN customer_education IS NULL OR customer_education = 'None' THEN 1 ELSE 0 END) AS NVARCHAR)
FROM dbo.stg_sales;
INSERT @kq SELECT N'customer_occupation thiếu', 'R10', '3649',
       CAST(SUM(CASE WHEN customer_occupation IS NULL OR customer_occupation = 'None' THEN 1 ELSE 0 END) AS NVARCHAR)
FROM dbo.stg_sales;
INSERT @kq SELECT N'customer_membership_status thiếu', 'R10', '12088',
       CAST(SUM(CASE WHEN customer_membership_status IS NULL OR customer_membership_status = 'None' THEN 1 ELSE 0 END) AS NVARCHAR)
FROM dbo.stg_sales;
INSERT @kq SELECT N'Khóa rỗng (R01)', 'R01', '0',
       CAST(SUM(CASE WHEN transaction_id IS NULL OR customer_id IS NULL OR store_id IS NULL OR product_id IS NULL
                     THEN 1 ELSE 0 END) AS NVARCHAR) FROM dbo.stg_sales;

-- 5. Cột kiểm toán: mọi dòng thuộc cùng một lần chạy
INSERT @kq SELECT N'Số etl_run_id khác nhau trong Stage', '4.3', '1',
       CAST(COUNT(DISTINCT etl_run_id) AS NVARCHAR) FROM dbo.stg_sales;

SELECT stt, kiem_tra, muc_doc, doc_ghi, stage_co,
       CASE WHEN doc_ghi = stage_co THEN N'✅ khớp' ELSE N'❌ lệch' END AS ket_qua
FROM @kq ORDER BY stt;

-- 6. Nhật ký 5 lần chạy gần nhất của package source_to_stage (metadata mục 6.5)
SELECT TOP 5 l.run_id, p.package_name, l.source_file, l.start_time, l.end_time,
       DATEDIFF(SECOND, l.start_time, l.end_time) AS giay, l.rows_read, l.rows_loaded, s.status_name, l.message
FROM Supermarket_DDS.meta.etl_run_log l
JOIN Supermarket_DDS.meta.package p ON p.package_id = l.package_id
JOIN Supermarket_DDS.meta.status  s ON s.status_id  = l.status_id
WHERE p.package_name = 'source_to_stage'
ORDER BY l.run_id DESC;

-- 7. Nhật ký khớp với Stage?
SELECT TOP 1 l.run_id, l.rows_loaded AS log_rows_loaded, s.so_dong_stage,
       CASE WHEN l.rows_loaded = s.so_dong_stage THEN N'✅ khớp' ELSE N'❌ lệch' END AS ket_qua
FROM Supermarket_DDS.meta.etl_run_log l
CROSS JOIN (SELECT COUNT(*) AS so_dong_stage, MAX(etl_run_id) AS run_id FROM dbo.stg_sales) s
WHERE l.run_id = s.run_id;

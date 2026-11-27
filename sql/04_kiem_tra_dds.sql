/* =====================================================================
   04 – KIỂM TRA DDS VÀ METADATA (chạy sau pipeline Mage.ai stage_to_dds)
   Phần A: đối soát DDS theo doc mục 5.10.
   Phần B: các câu hỏi kiểm toán ở doc mục 6.6, trả lời bằng schema meta.
   Phần C: tính lại 72 chỉ số khảo sát ở doc mục 3.9 trên Star Schema và so với doc.
   ===================================================================== */
USE Supermarket_DDS;
GO
SET NOCOUNT ON;

/* ---------- A. Đối soát DDS (doc mục 5.10) -------------------------- */
DECLARE @kq TABLE (stt INT IDENTITY, kiem_tra NVARCHAR(200), mong_doi NVARCHAR(50), thuc_te NVARCHAR(50));

INSERT @kq SELECT N'Số dòng FACT_SALES', '120000', CAST(COUNT(*) AS NVARCHAR) FROM dbo.FACT_SALES;
INSERT @kq SELECT N'transaction_id trùng trong FACT_SALES', '0',
       CAST(COUNT(*) - COUNT(DISTINCT transaction_id) AS NVARCHAR) FROM dbo.FACT_SALES;
INSERT @kq SELECT N'SUM(net_sales) Completed', '9482650.06',
       CAST(SUM(CASE WHEN is_completed = 1 THEN net_sales END) AS NVARCHAR) FROM dbo.FACT_SALES;
INSERT @kq SELECT N'SUM(gross_profit) Completed', '3574128.31',
       CAST(SUM(CASE WHEN is_completed = 1 THEN gross_profit END) AS NVARCHAR) FROM dbo.FACT_SALES;
INSERT @kq SELECT N'Số đơn Completed', '113931', CAST(SUM(CAST(is_completed AS INT)) AS NVARCHAR) FROM dbo.FACT_SALES;
INSERT @kq SELECT N'Giao dịch lỗ (Completed, BR09)', '7276',
       CAST(SUM(CAST(is_loss_making AS INT) * CAST(is_completed AS INT)) AS NVARCHAR) FROM dbo.FACT_SALES;
INSERT @kq SELECT N'Dòng lệch công thức tiền (> 0,02)', '0',
       CAST(SUM(CASE WHEN ABS(gross_sales - discount_amount - net_sales) > 0.02
                       OR ABS(net_sales - cost_of_goods_sold - gross_profit) > 0.02 THEN 1 ELSE 0 END) AS NVARCHAR)
FROM dbo.FACT_SALES;
INSERT @kq SELECT N'Khóa ngoại mồ côi', '0', CAST(COUNT(*) AS NVARCHAR)
FROM dbo.FACT_SALES f
WHERE NOT EXISTS (SELECT 1 FROM dbo.DIM_DATE d WHERE d.date_key = f.date_key)
   OR NOT EXISTS (SELECT 1 FROM dbo.DIM_TIME t WHERE t.time_key = f.time_key)
   OR NOT EXISTS (SELECT 1 FROM dbo.DIM_CUSTOMER c WHERE c.customer_key = f.customer_key)
   OR NOT EXISTS (SELECT 1 FROM dbo.DIM_STORE s WHERE s.store_key = f.store_key)
   OR NOT EXISTS (SELECT 1 FROM dbo.DIM_PRODUCT p WHERE p.product_key = f.product_key)
   OR NOT EXISTS (SELECT 1 FROM dbo.DIM_CHANNEL x WHERE x.channel_key = f.channel_key)
   OR NOT EXISTS (SELECT 1 FROM dbo.DIM_PAYMENT x WHERE x.payment_key = f.payment_key)
   OR NOT EXISTS (SELECT 1 FROM dbo.DIM_PROMOTION x WHERE x.promotion_key = f.promotion_key)
   OR NOT EXISTS (SELECT 1 FROM dbo.DIM_MARKETING x WHERE x.marketing_key = f.marketing_key)
   OR NOT EXISTS (SELECT 1 FROM dbo.DIM_SHOPPING_MISSION x WHERE x.mission_key = f.mission_key);
INSERT @kq SELECT N'Khách có ≠ 1 phiên bản hiện hành', '0', CAST(COUNT(*) AS NVARCHAR)
FROM (SELECT customer_id FROM dbo.DIM_CUSTOMER GROUP BY customer_id HAVING SUM(is_current) <> 1) x;
INSERT @kq SELECT N'DIM_DATE: số ngày (không tính Unknown)', '731', CAST(COUNT(*) AS NVARCHAR)
FROM dbo.DIM_DATE WHERE date_key > 0;
INSERT @kq SELECT N'DIM_DATE: số ngày lễ theo lịch Mỹ', '18', CAST(SUM(CAST(is_holiday AS INT)) AS NVARCHAR)
FROM dbo.DIM_DATE;
INSERT @kq SELECT N'Số khách / cửa hàng / sản phẩm (không tính Unknown)', '75799 / 200 / 5000',
       CONCAT((SELECT COUNT(*) FROM dbo.DIM_CUSTOMER WHERE customer_key > 0), ' / ',
              (SELECT COUNT(*) FROM dbo.DIM_STORE WHERE store_key > 0), ' / ',
              (SELECT COUNT(*) FROM dbo.DIM_PRODUCT WHERE product_key > 0));
INSERT @kq SELECT N'% Completed / Pending / Failed', '94.94 / 3.03 / 2.03',
       CONCAT(CAST(ROUND(100.0 * SUM(CASE WHEN p.payment_status = 'Completed' THEN 1 ELSE 0 END) / COUNT(*), 2) AS DECIMAL(5,2)), ' / ',
              CAST(ROUND(100.0 * SUM(CASE WHEN p.payment_status = 'Pending'   THEN 1 ELSE 0 END) / COUNT(*), 2) AS DECIMAL(5,2)), ' / ',
              CAST(ROUND(100.0 * SUM(CASE WHEN p.payment_status = 'Failed'    THEN 1 ELSE 0 END) / COUNT(*), 2) AS DECIMAL(5,2)))
FROM dbo.FACT_SALES f JOIN dbo.DIM_PAYMENT p ON p.payment_key = f.payment_key;

SELECT stt, kiem_tra, mong_doi, thuc_te,
       CASE WHEN mong_doi = thuc_te THEN N'✅ khớp' ELSE N'❌ lệch' END AS ket_qua
FROM @kq ORDER BY stt;

/* ---------- B. Câu hỏi kiểm toán (doc mục 6.6) ---------------------- */

-- B1. Các lần chạy gần nhất: thành công không, mất bao lâu, bao nhiêu dòng?
SELECT TOP 10 l.run_id, p.package_name, l.start_time, DATEDIFF(SECOND, l.start_time, l.end_time) AS giay,
       l.rows_read, l.rows_loaded, l.rows_rejected, l.rows_fixed, s.status_name, l.message
FROM meta.etl_run_log l
JOIN meta.package p ON p.package_id = l.package_id
JOIN meta.status  s ON s.status_id  = l.status_id
ORDER BY l.run_id DESC;

-- B2. Trạng thái hiện tại của từng data flow (ETL process metadata)
SELECT df.data_flow_id, df.data_flow_name, p.package_name, df.step_order, df.load_type,
       s.status_name, df.LSET, df.CET, df.last_run_id
FROM meta.data_flow df
JOIN meta.package p ON p.package_id = df.package_id
JOIN meta.status  s ON s.status_id  = df.status_id
ORDER BY df.package_id, df.step_order;

-- B3. Lần chạy stage_to_dds gần nhất: bao nhiêu giao dịch bị loại / được sửa theo từng quy tắc?
SELECT r.rule_id, r.rule_name, r.rule_type, r.action, t.event_type_name, e.rows_affected, s.status_name
FROM meta.event_log e
JOIN meta.event_type t ON t.event_type_id = e.event_type_id
JOIN meta.dq_rule    r ON r.rule_id       = e.rule_id
JOIN meta.status     s ON s.status_id     = e.status_id
WHERE e.run_id = (SELECT MAX(run_id) FROM meta.etl_run_log WHERE package_id = 2)
ORDER BY r.rule_id;

-- B4. Toàn bộ sự kiện của lần chạy stage_to_dds gần nhất (trừ từng dbt test)
SELECT e.event_id, e.event_time, t.event_type_name, df.data_flow_name, e.rule_id, e.rows_affected,
       s.status_name, e.message
FROM meta.event_log e
JOIN meta.event_type t ON t.event_type_id = e.event_type_id
JOIN meta.status     s ON s.status_id     = e.status_id
LEFT JOIN meta.data_flow df ON df.data_flow_id = e.data_flow_id
WHERE e.run_id = (SELECT MAX(run_id) FROM meta.etl_run_log WHERE package_id = 2)
  AND t.event_type_name NOT IN ('DQ_TEST')
ORDER BY e.event_id;

-- B5. Data flow nào từng lỗi?
SELECT df.data_flow_name, COUNT(*) AS so_lan_loi, MAX(e.event_time) AS lan_loi_gan_nhat
FROM meta.event_log e
JOIN meta.data_flow df ON df.data_flow_id = e.data_flow_id
WHERE e.event_type_id = 9      -- ERROR
GROUP BY df.data_flow_name;

-- B6. Truy vết một dòng Fact: nạp ở lần chạy nào, từ tệp nguồn nào?
SELECT TOP 1 f.transaction_id, f.etl_run_id AS lan_chay_nap_fact, l.start_time AS thoi_diem_nap,
       s.etl_run_id AS lan_chay_nap_stage, s.source_file
FROM dbo.FACT_SALES f
JOIN meta.etl_run_log l ON l.run_id = f.etl_run_id
JOIN Supermarket_Stage.dbo.stg_sales s ON s.transaction_id = f.transaction_id
ORDER BY f.sales_key;

/* ---------- C. Tính lại các con số khảo sát ở doc mục 3.9 trên DDS --------------------------------
   Doc mục 3.9 tính thử trên tệp CSV. Phần này tính lại bằng SQL trên Star Schema (cách Power BI sẽ đọc)
   và so với số trong doc, làm tròn đúng số chữ số thập phân doc dùng (cột so_le).                    */
IF OBJECT_ID('tempdb..#c') IS NOT NULL DROP TABLE #c;
SELECT f.*, d.[year], d.[month], d.is_weekend, d.is_holiday, d.full_date, s.store_region,
       p.product_id, p.product_department, p.brand_type, p.discount_percent, p.is_high_discount,
       c.customer_id, c.customer_segment, c.loyalty_program_member,
       ch.sales_channel, pa.payment_method, pr.promotion_active, pr.coupon_used, m.shopping_mission, t.shopping_period
INTO #c
FROM dbo.FACT_SALES f
JOIN dbo.DIM_DATE d             ON d.date_key       = f.date_key
JOIN dbo.DIM_STORE s            ON s.store_key      = f.store_key
JOIN dbo.DIM_PRODUCT p          ON p.product_key    = f.product_key
JOIN dbo.DIM_CUSTOMER c         ON c.customer_key   = f.customer_key
JOIN dbo.DIM_CHANNEL ch         ON ch.channel_key   = f.channel_key
JOIN dbo.DIM_PAYMENT pa         ON pa.payment_key   = f.payment_key
JOIN dbo.DIM_PROMOTION pr       ON pr.promotion_key = f.promotion_key
JOIN dbo.DIM_SHOPPING_MISSION m ON m.mission_key    = f.mission_key
JOIN dbo.DIM_TIME t             ON t.time_key       = f.time_key
WHERE f.is_completed = 1;                                   -- BR01

DECLARE @tot DECIMAL(18,2) = (SELECT SUM(net_sales) FROM #c), @n INT = (SELECT COUNT(*) FROM #c);
DECLARE @k TABLE (stt INT IDENTITY, cau_hoi VARCHAR(4), chi_so NVARCHAR(120), mong_doi DECIMAL(18,2),
                  thuc_te DECIMAL(18,6), so_le TINYINT);

-- Nhóm 1 – Sales
INSERT @k SELECT 'S1', N'Doanh thu',            9482650.06, @tot, 2;
INSERT @k SELECT 'S1', N'Lợi nhuận gộp',        3574128.31, SUM(gross_profit), 2 FROM #c;
INSERT @k SELECT 'S1', N'Biên lợi nhuận %',     37.69, 100.0 * SUM(gross_profit) / @tot, 2 FROM #c;
INSERT @k SELECT 'S1', N'Số đơn',               113931, @n, 0;
INSERT @k SELECT 'S1', N'Doanh thu 2023',       4745360, SUM(net_sales), 0 FROM #c WHERE [year] = 2023;
INSERT @k SELECT 'S1', N'Doanh thu 2024',       4737290, SUM(net_sales), 0 FROM #c WHERE [year] = 2024;
INSERT @k SELECT 'S2', N'YoY 2024 %',           -0.17, 100.0 * SUM(CASE WHEN [year] = 2024 THEN net_sales END)
                                                       / SUM(CASE WHEN [year] = 2023 THEN net_sales END) - 100, 2 FROM #c;
WITH m AS (SELECT [month], 100.0 * SUM(CASE WHEN [year] = 2024 THEN net_sales END)
                               / SUM(CASE WHEN [year] = 2023 THEN net_sales END) - 100 AS yoy FROM #c GROUP BY [month])
INSERT @k SELECT 'S2', N'Tháng YoY thấp nhất', 7, (SELECT TOP 1 [month] FROM m ORDER BY yoy), 0
UNION ALL SELECT 'S2', N'Mức YoY thấp nhất %', -6.16, (SELECT MIN(yoy) FROM m), 2
UNION ALL SELECT 'S2', N'Tháng YoY cao nhất',   6, (SELECT TOP 1 [month] FROM m ORDER BY yoy DESC), 0
UNION ALL SELECT 'S2', N'Mức YoY cao nhất %',   4.35, (SELECT MAX(yoy) FROM m), 2;
INSERT @k SELECT 'S3', N'East chiếm % doanh thu', 25.1, 100.0 * SUM(net_sales) / @tot, 1 FROM #c WHERE store_region = 'East';
INSERT @k SELECT 'S4', N'Food % doanh thu',      38.9, 100.0 * SUM(net_sales) / @tot, 1 FROM #c WHERE product_department = 'Food';
INSERT @k SELECT 'S4', N'Beverages % doanh thu', 10.9, 100.0 * SUM(net_sales) / @tot, 1 FROM #c WHERE product_department = 'Beverages';
INSERT @k SELECT 'S4', N'Household % doanh thu', 10.0, 100.0 * SUM(net_sales) / @tot, 1 FROM #c WHERE product_department = 'Household';
INSERT @k SELECT 'S5', N'Cuối tuần % số đơn',    28.6, 100.0 * SUM(CAST(is_weekend AS INT)) / @n, 1 FROM #c;
INSERT @k SELECT 'S5', N'AOV ngày lễ (lịch Mỹ)', 83.15, AVG(net_sales), 2 FROM #c WHERE is_holiday = 1;
INSERT @k SELECT 'S5', N'AOV ngày thường',       83.23, AVG(net_sales), 2 FROM #c WHERE is_holiday = 0;
INSERT @k SELECT 'S6', N'AOV toàn chuỗi',        83.23, @tot / @n, 2;
INSERT @k SELECT 'S6', N'Đơn vị mỗi đơn',        8.5, AVG(CAST(quantity_sold AS FLOAT)), 1 FROM #c;

-- Nhóm 2 – Product & Pricing
WITH pr AS (SELECT product_id, SUM(net_sales) AS ns, SUM(gross_profit) AS gp,
                   ROW_NUMBER() OVER (ORDER BY SUM(net_sales) DESC) AS rn, COUNT(*) OVER () AS cnt
            FROM #c GROUP BY product_id)
INSERT @k SELECT 'P1', N'Top 20% SP chiếm % doanh thu', 50.6, 100.0 * SUM(CASE WHEN rn <= cnt / 5 THEN ns END) / @tot, 1 FROM pr
UNION ALL SELECT 'P3', N'Số sản phẩm lỗ',        318,    (SELECT COUNT(*) FROM pr WHERE gp < 0), 0
UNION ALL SELECT 'P3', N'Doanh thu SP lỗ',       320942, (SELECT SUM(ns) FROM pr WHERE gp < 0), 0
UNION ALL SELECT 'P3', N'Tiền lỗ của SP lỗ',     56553,  (SELECT -SUM(gp) FROM pr WHERE gp < 0), 0;
WITH dm AS (SELECT product_department, 100.0 * SUM(gross_profit) / SUM(net_sales) AS mg FROM #c GROUP BY product_department)
INSERT @k SELECT 'P4', N'Biên ngành hàng thấp nhất %', 34.93, MIN(mg), 2 FROM dm
UNION ALL SELECT 'P4', N'Biên ngành hàng cao nhất %', 40.11, (SELECT MAX(mg) FROM dm), 2;
INSERT @k SELECT 'P4', N'Biên Premium %',     36.50, 100.0 * SUM(gross_profit) / SUM(net_sales), 2 FROM #c WHERE brand_type = 'Premium';
INSERT @k SELECT 'P4', N'Biên Store Brand %', 38.26, 100.0 * SUM(gross_profit) / SUM(net_sales), 2 FROM #c WHERE brand_type = 'Store Brand';
INSERT @k SELECT 'P5', N'Biên ở chiết khấu ' + CAST(CAST(discount_percent * 100 AS INT) AS NVARCHAR) + '%',
       CASE CAST(discount_percent * 100 AS INT) WHEN 0 THEN 46.10 WHEN 20 THEN 30.30 WHEN 30 THEN 24.10
                                                WHEN 40 THEN 8.29 ELSE -6.45 END,
       100.0 * SUM(gross_profit) / SUM(net_sales), 2
FROM #c WHERE CAST(discount_percent * 100 AS INT) IN (0, 20, 30, 40, 50) GROUP BY discount_percent;

-- Nhóm 3 – Operational Risk
INSERT @k SELECT 'O2', N'Số giao dịch lỗ',            7276,  SUM(CAST(is_loss_making AS INT)), 0 FROM #c;
INSERT @k SELECT 'O2', N'Tổng tiền lỗ',                56553, -SUM(CASE WHEN is_loss_making = 1 THEN gross_profit END), 0 FROM #c;
INSERT @k SELECT 'O2', N'Giao dịch lỗ khi chiết khấu < 20%', 0, COALESCE(SUM(CAST(is_loss_making AS INT)), 0), 0 FROM #c WHERE discount_percent < 0.2;
INSERT @k SELECT 'O2', N'Tỷ lệ lỗ ở chiết khấu 50% %', 57.8, 100.0 * SUM(CAST(is_loss_making AS INT)) / COUNT(*), 1 FROM #c WHERE discount_percent = 0.5;
INSERT @k SELECT 'O3', N'Chiết khấu ≥ 30%: % doanh thu', 11.02, 100.0 * SUM(net_sales) / @tot, 2 FROM #c WHERE is_high_discount = 1;
INSERT @k SELECT 'O3', N'Chiết khấu ≥ 30%: lợi nhuận',   112647, SUM(gross_profit), 0 FROM #c WHERE is_high_discount = 1;
INSERT @k SELECT 'O4', N'Tỷ lệ trả hàng %',   3.06, 100.0 * SUM(CAST(return_flag AS INT)) / @n, 2 FROM #c;
INSERT @k SELECT 'O4', N'Tỷ lệ khiếu nại %',  2.97, 100.0 * SUM(CAST(complaint_flag AS INT)) / @n, 2 FROM #c;
INSERT @k SELECT 'O4', N'Thời gian chờ TB (phút)', 5.23, AVG(checkout_wait_minutes), 2 FROM #c;
INSERT @k SELECT 'O5', N'% Failed + Pending (mọi giao dịch)', 5.06,
       100.0 * SUM(CASE WHEN p.payment_status <> 'Completed' THEN 1 ELSE 0 END) / COUNT(*), 2
FROM dbo.FACT_SALES f JOIN dbo.DIM_PAYMENT p ON p.payment_key = f.payment_key;
INSERT @k SELECT 'O5', N'% Failed (mọi giao dịch)', 2.03,
       100.0 * SUM(CASE WHEN p.payment_status = 'Failed' THEN 1 ELSE 0 END) / COUNT(*), 2
FROM dbo.FACT_SALES f JOIN dbo.DIM_PAYMENT p ON p.payment_key = f.payment_key;

-- Hành vi khách hàng
IF OBJECT_ID('tempdb..#cu') IS NOT NULL DROP TABLE #cu;
SELECT customer_id, COUNT(*) AS n, SUM(net_sales) AS m, DATEDIFF(DAY, MAX(full_date), '2024-12-31') AS recency,
       SUM(CASE WHEN [year] = 2023 THEN 1 ELSE 0 END) AS n23, SUM(CASE WHEN [year] = 2024 THEN 1 ELSE 0 END) AS n24
INTO #cu FROM #c GROUP BY customer_id;
DECLARE @nc INT = (SELECT COUNT(*) FROM #cu);
INSERT @k SELECT 'C1', N'Số khách có giao dịch Completed', 73561, @nc, 0;
WITH sg AS (SELECT AVG(net_sales) AS aov FROM #c GROUP BY customer_segment)
INSERT @k SELECT 'C1', N'AOV theo phân khúc thấp nhất', 82.27, MIN(aov), 2 FROM sg
UNION ALL SELECT 'C1', N'AOV theo phân khúc cao nhất',  83.90, (SELECT MAX(aov) FROM sg), 2;
INSERT @k SELECT 'C2', N'Số khách mua ≥ 2 lần', 29547, COUNT(*), 0 FROM #cu WHERE n >= 2;
INSERT @k SELECT 'C2', N'% khách mua ≥ 2 lần',  40.2, 100.0 * COUNT(*) / @nc, 1 FROM #cu WHERE n >= 2;
INSERT @k SELECT 'C2', N'Số đơn TB mỗi khách',  1.55, 1.0 * @n / @nc, 2;
INSERT @k SELECT 'C3', N'Khách mua cả 2023 và 2024', 17192, COUNT(*), 0 FROM #cu WHERE n23 > 0 AND n24 > 0;
WITH r AS (SELECT m, ROW_NUMBER() OVER (ORDER BY m DESC) AS rn FROM #cu)
INSERT @k SELECT 'C4', N'Top 10% khách chiếm % doanh thu', 35.0, 100.0 * SUM(m) / @tot, 1 FROM r WHERE rn <= @nc / 10;
INSERT @k SELECT TOP 1 'C4', N'Recency trung vị (ngày)', 283,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY recency) OVER (), 0 FROM #cu;
INSERT @k SELECT TOP 1 'C4', N'Monetary trung vị (USD)', 85.0,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY m) OVER (), 1 FROM #cu;
INSERT @k SELECT 'C5', N'Buổi sáng % số đơn',   58.1, 100.0 * COUNT(*) / @n, 1 FROM #c WHERE shopping_period = 'Morning';
INSERT @k SELECT 'C5', N'Late Night % số đơn',  1.5,  100.0 * COUNT(*) / @n, 1 FROM #c WHERE shopping_period = 'Late Night';
INSERT @k SELECT 'C6', N'In Store % số đơn',    59.7, 100.0 * COUNT(*) / @n, 1 FROM #c WHERE sales_channel = 'In Store';
INSERT @k SELECT 'C6', N'Mobile App % số đơn',  15.1, 100.0 * COUNT(*) / @n, 1 FROM #c WHERE sales_channel = 'Mobile App';
INSERT @k SELECT 'C6', N'Website % số đơn',     10.2, 100.0 * COUNT(*) / @n, 1 FROM #c WHERE sales_channel = 'Website';
INSERT @k SELECT 'C6', N'Credit Card % số đơn', 30.2, 100.0 * COUNT(*) / @n, 1 FROM #c WHERE payment_method = 'Credit Card';
INSERT @k SELECT 'C6', N'Cash % số đơn',        19.8, 100.0 * COUNT(*) / @n, 1 FROM #c WHERE payment_method = 'Cash';
INSERT @k SELECT 'C7', N'Weekly Stock-Up % số đơn', 25.2, 100.0 * COUNT(*) / @n, 1 FROM #c WHERE shopping_mission = 'Weekly Stock-Up';
INSERT @k SELECT 'C7', N'Routine Grocery % số đơn', 24.9, 100.0 * COUNT(*) / @n, 1 FROM #c WHERE shopping_mission = 'Routine Grocery';
INSERT @k SELECT 'C7', N'Quick Purchase % số đơn',  15.0, 100.0 * COUNT(*) / @n, 1 FROM #c WHERE shopping_mission = 'Quick Purchase';
INSERT @k SELECT 'C7', N'AOV Promotional Shopping (cao nhất)', 84.61, AVG(net_sales), 2 FROM #c WHERE shopping_mission = 'Promotional Shopping';
INSERT @k SELECT 'C8', N'% giao dịch có khuyến mãi', 35.2, 100.0 * SUM(CAST(promotion_active AS INT)) / @n, 1 FROM #c;
INSERT @k SELECT 'C8', N'% giao dịch dùng coupon',   14.0, 100.0 * SUM(CAST(coupon_used AS INT)) / @n, 1 FROM #c;
INSERT @k SELECT 'C8', N'AOV có khuyến mãi',    83.42, AVG(net_sales), 2 FROM #c WHERE promotion_active = 1;
INSERT @k SELECT 'C8', N'AOV không khuyến mãi', 83.13, AVG(net_sales), 2 FROM #c WHERE promotion_active = 0;
INSERT @k SELECT 'C8', N'Biên có khuyến mãi %',    37.61, 100.0 * SUM(gross_profit) / SUM(net_sales), 2 FROM #c WHERE promotion_active = 1;
INSERT @k SELECT 'C8', N'Biên không khuyến mãi %', 37.73, 100.0 * SUM(gross_profit) / SUM(net_sales), 2 FROM #c WHERE promotion_active = 0;
INSERT @k SELECT 'C9', N'Hội viên % số đơn', 70.0, 100.0 * SUM(CAST(loyalty_program_member AS INT)) / @n, 1 FROM #c;

SELECT stt, cau_hoi, chi_so, mong_doi AS doc_muc_3_9, CAST(ROUND(thuc_te, so_le) AS DECIMAL(18,2)) AS dds,
       CASE WHEN ROUND(thuc_te, so_le) = mong_doi THEN N'✅ khớp' ELSE N'❌ lệch' END AS ket_qua
FROM @k ORDER BY stt;

SELECT COUNT(*) AS tong_chi_so, SUM(CASE WHEN ROUND(thuc_te, so_le) = mong_doi THEN 1 ELSE 0 END) AS so_khop
FROM @k;

/* ---------- D. Chứng minh dùng cả FULL LOAD và INCREMENTAL LOAD --------------------------------
   Dựa vào cột kiểm toán etl_run_id (lần chạy đã tạo / cập nhật mỗi dòng – doc mục 6.5.4):
     - Full load    : mọi dòng mang run_id của lần chạy GẦN NHẤT (bị xóa và nạp lại mỗi lần).
     - Incremental  : dòng cũ GIỮ NGUYÊN run_id của lần nạp đầu tiên; lần chạy sau không nạp lại.
     - Upsert (DIM) : run tạo dòng giữ nguyên, run cập nhật (updated_run_id) là lần chạy gần nhất.   */
DECLARE @run_stage INT = (SELECT MAX(run_id) FROM meta.etl_run_log WHERE package_id = 1 AND status_id = 1);
DECLARE @run_dds   INT = (SELECT MAX(run_id) FROM meta.etl_run_log WHERE package_id = 2 AND status_id = 1);

SELECT N'stg_sales' AS bang, N'Full load (TRUNCATE + nạp lại)' AS kieu_nap, COUNT(*) AS so_dong,
       MIN(etl_run_id) AS run_tao_som_nhat, MAX(etl_run_id) AS run_tao_muon_nhat, NULL AS run_cap_nhat,
       @run_stage AS run_gan_nhat_cua_package,
       CASE WHEN MIN(etl_run_id) = @run_stage THEN N'✅ mọi dòng vừa được nạp lại ở lần chạy gần nhất' END AS bang_chung
FROM Supermarket_Stage.dbo.stg_sales
UNION ALL
SELECT N'FACT_SALES', N'Incremental (insert-only)', COUNT(*), MIN(etl_run_id), MAX(etl_run_id), NULL, @run_dds,
       CASE WHEN MAX(etl_run_id) < @run_dds THEN N'✅ dòng cũ giữ nguyên lần nạp đầu, lần chạy gần nhất không nạp lại' END
FROM dbo.FACT_SALES
UNION ALL
SELECT N'DIM_CUSTOMER', N'Incremental (UPSERT + SCD 2)', COUNT(*), MIN(etl_run_id), MAX(etl_run_id), MAX(updated_run_id), @run_dds,
       CASE WHEN MAX(etl_run_id) < @run_dds AND MAX(updated_run_id) = @run_dds
            THEN N'✅ khóa và run tạo giữ nguyên, chỉ cập nhật thuộc tính' END
FROM dbo.DIM_CUSTOMER
UNION ALL
SELECT N'DIM_STORE', N'Incremental (UPSERT, SCD 1)', COUNT(*), MIN(etl_run_id), MAX(etl_run_id), MAX(updated_run_id), @run_dds,
       CASE WHEN MAX(etl_run_id) < @run_dds AND MAX(updated_run_id) = @run_dds
            THEN N'✅ khóa và run tạo giữ nguyên, chỉ cập nhật thuộc tính' END
FROM dbo.DIM_STORE;

-- Số dòng Fact được thêm ở từng lần chạy stage_to_dds thành công: lần đầu 120.000, các lần sau 0
SELECT l.run_id, l.start_time, l.rows_read AS so_dong_stage, l.rows_loaded AS fact_them_moi
FROM meta.etl_run_log l
WHERE l.package_id = 2 AND l.status_id = 1
ORDER BY l.run_id;

-- Kiểu nạp khai báo cho từng data flow (ETL process metadata)
SELECT data_flow_id, data_flow_name, load_type, target_object FROM meta.data_flow ORDER BY data_flow_id;

/* =====================================================================
   05 – KIỂM CHỨNG SỐ LIỆU NGUỒN BẰNG SQL (thay cho scripts/01_kiem_chung_doc.py)
   Tính lại các con số khảo sát trong "Data Modeling Doc.docx" trực tiếp trên
   Supermarket_Stage.dbo.stg_sales – bảng giữ NGUYÊN giá trị gốc của 78 cột nguồn
   (chưa sửa, chưa lọc) – rồi so với số ghi trong doc.

   Quy ước giống script Python:
     - "Gốc"       : cả 120.000 dòng, chưa sửa lỗi.
     - "Sau R05"   : sửa 1.200 dòng quantity bị phóng đại: net_sales = sales_revenue,
                     gross_profit = net_sales − cost_of_goods_sold.
     - "Completed" : chỉ giao dịch payment_status = 'Completed', sau R05 (BR01) –
                     nền mặc định của các câu hỏi ở mục 3.9.
     - Ô "thiếu"   : NULL hoặc chữ 'None'. pandas mặc định đọc chữ "None" thành ô trống,
                     còn pipeline Mage giữ nguyên chữ "None" (keep_default_na=False).

   Không tính được ở đây (cần các cột đã bị loại theo R14, chỉ có trong tệp CSV):
     323 cột, 28 cột có giá trị thiếu, 1.799 dòng refund, 39,1% hết hạn, overstock.
     Các số này xem ket_qua_kiem_chung.md (script Python đọc đủ 323 cột).
   ===================================================================== */
USE Supermarket_Stage;
GO
SET NOCOUNT ON;

/* ---------- Dữ liệu dùng chung ---------- */
IF OBJECT_ID('tempdb..#f') IS NOT NULL DROP TABLE #f;
SELECT s.*,
       CASE WHEN quantity <> quantity_sold THEN sales_revenue ELSE net_sales END AS net_fix
INTO #f
FROM dbo.stg_sales AS s;
ALTER TABLE #f ADD gp_fix FLOAT;
UPDATE #f SET gp_fix = net_fix - cost_of_goods_sold;

IF OBJECT_ID('tempdb..#c') IS NOT NULL DROP TABLE #c;
SELECT * INTO #c FROM #f WHERE payment_status = 'Completed';

/* Số liệu theo khách (Completed) */
IF OBJECT_ID('tempdb..#cs') IS NOT NULL DROP TABLE #cs;
SELECT customer_id,
       COUNT(*)                         AS n,
       SUM(net_fix)                     AS m,
       MIN(transaction_date)            AS first_d,
       MAX(transaction_date)            AS last_d,
       COUNT(DISTINCT product_department) AS n_dept
INTO #cs
FROM #c GROUP BY customer_id;

DECLARE @kq TABLE (stt INT IDENTITY, muc NVARCHAR(20), chi_so NVARCHAR(200), doc NVARCHAR(60), sql_tinh NVARCHAR(60));
DECLARE @N FLOAT = (SELECT COUNT(*) FROM #f), @NC FLOAT = (SELECT COUNT(*) FROM #c);

/* ---------- Mục 3.1 – Tổng quan bộ dữ liệu ---------- */
INSERT @kq (muc, chi_so, doc, sql_tinh)
SELECT '3.1', N'Số dòng', '120000', CAST(COUNT(*) AS NVARCHAR) FROM #f UNION ALL
SELECT '3.1', N'Số transaction_id khác nhau', '120000', CAST(COUNT(DISTINCT transaction_id) AS NVARCHAR) FROM #f UNION ALL
SELECT '3.1', N'Số ngày có giao dịch', '730', CAST(COUNT(DISTINCT transaction_date) AS NVARCHAR) FROM #f UNION ALL
SELECT '3.1', N'Ngày đầu – ngày cuối', '2023-01-01 – 2024-12-30',
       CONVERT(NVARCHAR, MIN(transaction_date), 23) + N' – ' + CONVERT(NVARCHAR, MAX(transaction_date), 23) FROM #f UNION ALL
SELECT '3.1', N'Số dòng năm 2023 / 2024', '60045 / 59955',
       CAST(SUM(CASE WHEN year = 2023 THEN 1 ELSE 0 END) AS NVARCHAR) + ' / ' + CAST(SUM(CASE WHEN year = 2024 THEN 1 ELSE 0 END) AS NVARCHAR) FROM #f UNION ALL
SELECT '3.1', N'Số khu vực cửa hàng', '5', CAST(COUNT(DISTINCT store_region) AS NVARCHAR) FROM #f UNION ALL
SELECT '3.1', N'Số cửa hàng / sản phẩm / khách hàng', '200 / 5000 / 75799',
       CAST(COUNT(DISTINCT store_id) AS NVARCHAR) + ' / ' + CAST(COUNT(DISTINCT product_id) AS NVARCHAR) + ' / ' + CAST(COUNT(DISTINCT customer_id) AS NVARCHAR) FROM #f UNION ALL
SELECT '3.1', N'Ngành hàng / danh mục / danh mục con / thương hiệu', '11 / 45 / 140 / 130',
       CAST(COUNT(DISTINCT product_department) AS NVARCHAR) + ' / ' + CAST(COUNT(DISTINCT product_category) AS NVARCHAR) + ' / '
       + CAST(COUNT(DISTINCT product_subcategory) AS NVARCHAR) + ' / ' + CAST(COUNT(DISTINCT brand) AS NVARCHAR) FROM #f UNION ALL
SELECT '3.1', N'Completed / Pending / Failed (dòng)', '113931 / 3633 / 2436',
       CAST(SUM(CASE WHEN payment_status = 'Completed' THEN 1 ELSE 0 END) AS NVARCHAR) + ' / '
       + CAST(SUM(CASE WHEN payment_status = 'Pending' THEN 1 ELSE 0 END) AS NVARCHAR) + ' / '
       + CAST(SUM(CASE WHEN payment_status = 'Failed' THEN 1 ELSE 0 END) AS NVARCHAR) FROM #f UNION ALL
SELECT '3.1', N'% Completed / Pending / Failed', '94.94 / 3.03 / 2.03',
       CAST(CAST(ROUND(100.0 * SUM(CASE WHEN payment_status = 'Completed' THEN 1 ELSE 0 END) / @N, 2) AS DECIMAL(9,2)) AS NVARCHAR) + ' / '
       + CAST(CAST(ROUND(100.0 * SUM(CASE WHEN payment_status = 'Pending' THEN 1 ELSE 0 END) / @N, 2) AS DECIMAL(9,2)) AS NVARCHAR) + ' / '
       + CAST(CAST(ROUND(100.0 * SUM(CASE WHEN payment_status = 'Failed' THEN 1 ELSE 0 END) / @N, 2) AS DECIMAL(9,2)) AS NVARCHAR) FROM #f UNION ALL
SELECT '3.1', N'Dòng trùng transaction_id', '0', CAST(COUNT(*) - COUNT(DISTINCT transaction_id) AS NVARCHAR) FROM #f;

/* ---------- Mục 3.3 – Giá trị thiếu ---------- */
INSERT @kq (muc, chi_so, doc, sql_tinh)
SELECT '3.3', N'customer_education thiếu %', '6.91',
       CAST(CAST(ROUND(100.0 * SUM(CASE WHEN ISNULL(customer_education, 'None') = 'None' THEN 1 ELSE 0 END) / @N, 2) AS DECIMAL(9,2)) AS NVARCHAR) FROM #f UNION ALL
SELECT '3.3', N'customer_occupation thiếu %', '3.04',
       CAST(CAST(ROUND(100.0 * SUM(CASE WHEN ISNULL(customer_occupation, 'None') = 'None' THEN 1 ELSE 0 END) / @N, 2) AS DECIMAL(9,2)) AS NVARCHAR) FROM #f UNION ALL
SELECT '3.3', N'customer_membership_status thiếu %', '10.07',
       CAST(CAST(ROUND(100.0 * SUM(CASE WHEN ISNULL(customer_membership_status, 'None') = 'None' THEN 1 ELSE 0 END) / @N, 2) AS DECIMAL(9,2)) AS NVARCHAR) FROM #f;

/* ---------- Mục 3.4 – Thuộc tính ổn định theo mã (số mã có > 1 giá trị) ---------- */
INSERT @kq (muc, chi_so, doc, sql_tinh)
SELECT '3.4', N'Khách hàng (14 thuộc tính): số mã vi phạm', '0', CAST(COUNT(*) AS NVARCHAR) FROM (
    SELECT customer_id FROM #f GROUP BY customer_id
    HAVING COUNT(DISTINCT customer_age) > 1 OR COUNT(DISTINCT customer_gender) > 1 OR COUNT(DISTINCT customer_marital_status) > 1
        OR COUNT(DISTINCT customer_education) > 1 OR COUNT(DISTINCT customer_occupation) > 1 OR COUNT(DISTINCT household_size) > 1
        OR COUNT(DISTINCT number_of_children) > 1 OR COUNT(DISTINCT customer_area_type) > 1 OR COUNT(DISTINCT customer_region) > 1
        OR COUNT(DISTINCT customer_segment) > 1 OR COUNT(DISTINCT membership_tier) > 1 OR COUNT(DISTINCT customer_membership_status) > 1
        OR COUNT(DISTINCT loyalty_program_member) > 1 OR COUNT(DISTINCT customer_since_year) > 1) x UNION ALL
SELECT '3.4', N'Cửa hàng (8 thuộc tính): số mã vi phạm', '0', CAST(COUNT(*) AS NVARCHAR) FROM (
    SELECT store_id FROM #f GROUP BY store_id
    HAVING COUNT(DISTINCT store_region) > 1 OR COUNT(DISTINCT store_city) > 1 OR COUNT(DISTINCT store_type) > 1
        OR COUNT(DISTINCT store_area_type) > 1 OR COUNT(DISTINCT store_age_years) > 1 OR COUNT(DISTINCT number_of_checkout_counters) > 1
        OR COUNT(DISTINCT number_of_self_checkout_counters) > 1 OR COUNT(DISTINCT store_operational_status) > 1) x UNION ALL
SELECT '3.4', N'Sản phẩm (14 thuộc tính): số mã vi phạm', '0', CAST(COUNT(*) AS NVARCHAR) FROM (
    SELECT product_id FROM #f GROUP BY product_id
    HAVING COUNT(DISTINCT product_name) > 1 OR COUNT(DISTINCT product_department) > 1 OR COUNT(DISTINCT product_category) > 1
        OR COUNT(DISTINCT product_subcategory) > 1 OR COUNT(DISTINCT brand) > 1 OR COUNT(DISTINCT brand_type) > 1
        OR COUNT(DISTINCT product_type) > 1 OR COUNT(DISTINCT product_segment) > 1 OR COUNT(DISTINCT country_of_origin) > 1
        OR COUNT(DISTINCT product_status) > 1 OR COUNT(DISTINCT unit_cost) > 1 OR COUNT(DISTINCT regular_price) > 1
        OR COUNT(DISTINCT discount_percent) > 1 OR COUNT(DISTINCT price_difference_from_competitor) > 1) x;

/* ---------- Mục 3.6, 3.7 – Lỗi số lượng và tác động lên doanh thu ---------- */
INSERT @kq (muc, chi_so, doc, sql_tinh)
SELECT '3.6', N'quantity ≠ quantity_sold (dòng) – R05', '1200', CAST(SUM(CASE WHEN quantity <> quantity_sold THEN 1 ELSE 0 END) AS NVARCHAR) FROM #f UNION ALL
SELECT '3.6', N'Doanh thu nếu KHÔNG sửa lỗi (mọi trạng thái)', '10454215.92', CAST(CAST(ROUND(SUM(net_sales), 2) AS DECIMAL(18,2)) AS NVARCHAR) FROM #f UNION ALL
SELECT '3.6', N'Doanh thu sau R05 (mọi trạng thái)', '9995644.58', CAST(CAST(ROUND(SUM(net_fix), 2) AS DECIMAL(18,2)) AS NVARCHAR) FROM #f UNION ALL
SELECT '3.6', N'Chênh lệch do 1.200 dòng lỗi %', '4.6', CAST(CAST(ROUND(100.0 * (SUM(net_sales) - SUM(net_fix)) / SUM(net_fix), 1) AS DECIMAL(9,1)) AS NVARCHAR) FROM #f UNION ALL
SELECT '3.7', N'R10 – dòng thiếu education / occupation / membership', '8291 / 3649 / 12088',
       CAST(SUM(CASE WHEN ISNULL(customer_education, 'None') = 'None' THEN 1 ELSE 0 END) AS NVARCHAR) + ' / '
       + CAST(SUM(CASE WHEN ISNULL(customer_occupation, 'None') = 'None' THEN 1 ELSE 0 END) AS NVARCHAR) + ' / '
       + CAST(SUM(CASE WHEN ISNULL(customer_membership_status, 'None') = 'None' THEN 1 ELSE 0 END) AS NVARCHAR) FROM #f;

/* ---------- Mục 3.9 – Câu hỏi kinh doanh (nền Completed, sau R05) ---------- */
INSERT @kq (muc, chi_so, doc, sql_tinh)
SELECT '3.9 S1', N'Doanh thu (USD)', '9482650.06', CAST(CAST(ROUND(SUM(net_fix), 2) AS DECIMAL(18,2)) AS NVARCHAR) FROM #c UNION ALL
SELECT '3.9 S1', N'Lợi nhuận gộp (USD)', '3574128.31', CAST(CAST(ROUND(SUM(gp_fix), 2) AS DECIMAL(18,2)) AS NVARCHAR) FROM #c UNION ALL
SELECT '3.9 S1', N'Biên lợi nhuận %', '37.69', CAST(CAST(ROUND(100.0 * SUM(gp_fix) / SUM(net_fix), 2) AS DECIMAL(9,2)) AS NVARCHAR) FROM #c UNION ALL
SELECT '3.9 S1', N'Số đơn', '113931', CAST(COUNT(*) AS NVARCHAR) FROM #c UNION ALL
SELECT '3.9 S1', N'Doanh thu 2023 / 2024 (USD)', '4745360 / 4737290',
       CAST(CAST(ROUND(SUM(CASE WHEN year = 2023 THEN net_fix END), 0) AS BIGINT) AS NVARCHAR) + ' / '
       + CAST(CAST(ROUND(SUM(CASE WHEN year = 2024 THEN net_fix END), 0) AS BIGINT) AS NVARCHAR) FROM #c UNION ALL
SELECT '3.9 S2', N'YoY 2024 %', '-0.17',
       CAST(CAST(ROUND(100.0 * (SUM(CASE WHEN year = 2024 THEN net_fix END) / SUM(CASE WHEN year = 2023 THEN net_fix END) - 1), 2) AS DECIMAL(9,2)) AS NVARCHAR) FROM #c UNION ALL
SELECT '3.9 S6', N'AOV toàn chuỗi (USD)', '83.23', CAST(CAST(ROUND(SUM(net_fix) / @NC, 2) AS DECIMAL(9,2)) AS NVARCHAR) FROM #c UNION ALL
SELECT '3.9 P6', N'Chênh giá đối thủ cố định theo SP (số SP vi phạm)', '0', CAST(COUNT(*) AS NVARCHAR) FROM (
    SELECT product_id FROM #f GROUP BY product_id HAVING COUNT(DISTINCT price_difference_from_competitor) > 1) x UNION ALL
SELECT '3.9 O2', N'Số giao dịch lỗ', '7276', CAST(SUM(CASE WHEN gp_fix < 0 THEN 1 ELSE 0 END) AS NVARCHAR) FROM #c UNION ALL
SELECT '3.9 O2', N'Tổng tiền lỗ (USD)', '56553', CAST(CAST(ROUND(-SUM(CASE WHEN gp_fix < 0 THEN gp_fix END), 0) AS BIGINT) AS NVARCHAR) FROM #c UNION ALL
SELECT '3.9 O2', N'Giao dịch lỗ khi chiết khấu < 20%', '0', CAST(SUM(CASE WHEN gp_fix < 0 AND discount_percent < 20 THEN 1 ELSE 0 END) AS NVARCHAR) FROM #c UNION ALL
SELECT '3.9 O3', N'Chiết khấu ≥ 30%: % doanh thu', '11.02',
       CAST(CAST(ROUND(100.0 * SUM(CASE WHEN discount_percent >= 30 THEN net_fix END) / SUM(net_fix), 2) AS DECIMAL(9,2)) AS NVARCHAR) FROM #c UNION ALL
SELECT '3.9 O3', N'Chiết khấu ≥ 30%: lợi nhuận (USD)', '112647', CAST(CAST(ROUND(SUM(CASE WHEN discount_percent >= 30 THEN gp_fix END), 0) AS BIGINT) AS NVARCHAR) FROM #c UNION ALL
SELECT '3.9 O4', N'Tỷ lệ trả hàng / khiếu nại %', '3.06 / 2.97',
       CAST(CAST(ROUND(100.0 * SUM(CASE WHEN return_flag = 'Yes' THEN 1 ELSE 0 END) / @NC, 2) AS DECIMAL(9,2)) AS NVARCHAR) + ' / '
       + CAST(CAST(ROUND(100.0 * SUM(CASE WHEN complaint_flag = 'Yes' THEN 1 ELSE 0 END) / @NC, 2) AS DECIMAL(9,2)) AS NVARCHAR) FROM #c UNION ALL
SELECT '3.9 O4', N'Thời gian chờ trung bình (phút)', '5.23', CAST(CAST(ROUND(AVG(checkout_wait_time_minutes), 2) AS DECIMAL(9,2)) AS NVARCHAR) FROM #c UNION ALL
SELECT '3.9 O5', N'% Failed + Pending', '5.06', CAST(CAST(ROUND(100.0 * (@N - @NC) / @N, 2) AS DECIMAL(9,2)) AS NVARCHAR) UNION ALL
SELECT '3.9 C1', N'Số khách có giao dịch Completed', '73561', CAST(COUNT(*) AS NVARCHAR) FROM #cs UNION ALL
SELECT '3.9 C2', N'Số khách mua ≥ 2 lần', '29547', CAST(SUM(CASE WHEN n >= 2 THEN 1 ELSE 0 END) AS NVARCHAR) FROM #cs UNION ALL
SELECT '3.9 C2', N'% khách mua ≥ 2 lần', '40.2', CAST(CAST(ROUND(100.0 * SUM(CASE WHEN n >= 2 THEN 1 ELSE 0 END) / COUNT(*), 1) AS DECIMAL(9,1)) AS NVARCHAR) FROM #cs UNION ALL
SELECT '3.9 C2', N'Số đơn trung bình mỗi khách', '1.55', CAST(CAST(ROUND(AVG(1.0 * n), 2) AS DECIMAL(9,2)) AS NVARCHAR) FROM #cs UNION ALL
SELECT '3.9 C6', N'In Store / Mobile App / Website % số đơn', '59.7 / 15.1 / 10.2',
       CAST(CAST(ROUND(100.0 * SUM(CASE WHEN sales_channel = 'In Store' THEN 1 ELSE 0 END) / @NC, 1) AS DECIMAL(9,1)) AS NVARCHAR) + ' / '
       + CAST(CAST(ROUND(100.0 * SUM(CASE WHEN sales_channel = 'Mobile App' THEN 1 ELSE 0 END) / @NC, 1) AS DECIMAL(9,1)) AS NVARCHAR) + ' / '
       + CAST(CAST(ROUND(100.0 * SUM(CASE WHEN sales_channel = 'Website' THEN 1 ELSE 0 END) / @NC, 1) AS DECIMAL(9,1)) AS NVARCHAR) FROM #c UNION ALL
SELECT '3.9 C9', N'Hội viên chiếm % số đơn', '70.0', CAST(CAST(ROUND(100.0 * SUM(CASE WHEN loyalty_program_member = 'Yes' THEN 1 ELSE 0 END) / @NC, 1) AS DECIMAL(9,1)) AS NVARCHAR) FROM #c UNION ALL
SELECT '3.9 C10', N'% khách mua lặp lại mua ≥ 2 ngành hàng', '83.5',
       CAST(CAST(ROUND(100.0 * SUM(CASE WHEN n_dept >= 2 THEN 1 ELSE 0 END) / COUNT(*), 1) AS DECIMAL(9,1)) AS NVARCHAR) FROM #cs WHERE n >= 2;

/* C2 – trung vị khoảng cách mua (TB mỗi khách = (lần cuối − lần đầu) / (số lần − 1)) */
INSERT @kq (muc, chi_so, doc, sql_tinh)
SELECT TOP 1 '3.9 C2', N'Trung vị khoảng cách giữa 2 lần mua (ngày)', '192',
       CAST(CAST(ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY 1.0 * DATEDIFF(DAY, first_d, last_d) / (n - 1)) OVER (), 0) AS INT) AS NVARCHAR)
FROM #cs WHERE n >= 2;

/* C3 – khách quay lại */
INSERT @kq (muc, chi_so, doc, sql_tinh)
SELECT '3.9 C3', N'Khách mua cả 2023 và 2024', '17192', CAST(COUNT(*) AS NVARCHAR) FROM (
    SELECT customer_id FROM #c GROUP BY customer_id HAVING MIN(year) = 2023 AND MAX(year) = 2024) x UNION ALL
SELECT '3.9 C3', N'% giao dịch 2024 của khách đã mua 2023', '37.8',
       CAST(CAST(ROUND(100.0 * SUM(CASE WHEN y.customer_id IS NOT NULL THEN 1 ELSE 0 END) / COUNT(*), 1) AS DECIMAL(9,1)) AS NVARCHAR)
FROM #c AS c
LEFT JOIN (SELECT DISTINCT customer_id FROM #c WHERE year = 2023) AS y ON y.customer_id = c.customer_id
WHERE c.year = 2024;

/* C4 – Recency, Monetary trung vị (ngày mốc 31/12/2024) */
INSERT @kq (muc, chi_so, doc, sql_tinh)
SELECT TOP 1 '3.9 C4', N'Recency trung vị (ngày) / Monetary trung vị (USD)', '283 / 85.0',
       CAST(CAST(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY DATEDIFF(DAY, last_d, '2024-12-31')) OVER () AS INT) AS NVARCHAR) + ' / '
       + CAST(CAST(ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY m) OVER (), 1) AS DECIMAL(9,1)) AS NVARCHAR)
FROM #cs;

/* O1, O7 – cửa hàng × tháng: doanh thu so với trung bình 24 tháng của chính cửa hàng đó */
;WITH ym AS (SELECT DISTINCT year, month FROM #c),
st AS (SELECT DISTINCT store_id FROM #c),
grid AS (
    SELECT st.store_id, ym.year, ym.month, ISNULL(SUM(c.net_fix), 0) AS rev
    FROM st CROSS JOIN ym
    LEFT JOIN #c AS c ON c.store_id = st.store_id AND c.year = ym.year AND c.month = ym.month
    GROUP BY st.store_id, ym.year, ym.month),
r AS (SELECT rev / AVG(rev) OVER (PARTITION BY store_id) AS ratio FROM grid)
INSERT @kq (muc, chi_so, doc, sql_tinh)
SELECT '3.9 O1', N'Cửa hàng – tháng mức Đỏ (< 50%) / Vàng (< 70%)', '146 / 817',
       CAST(SUM(CASE WHEN ratio < 0.5 THEN 1 ELSE 0 END) AS NVARCHAR) + ' / ' + CAST(SUM(CASE WHEN ratio < 0.7 THEN 1 ELSE 0 END) AS NVARCHAR)
FROM r
UNION ALL
SELECT '3.9 O7', N'Số cửa hàng – tháng', '4800', CAST(COUNT(*) AS NVARCHAR) FROM r;

/* ---------- Kết quả ---------- */
SELECT stt, muc, chi_so, doc AS doc_ghi, sql_tinh,
       CASE WHEN doc = sql_tinh THEN N'✅ khớp' ELSE N'❌ lệch' END AS ket_qua
FROM @kq ORDER BY stt;

SELECT COUNT(*) AS tong_chi_so,
       SUM(CASE WHEN doc = sql_tinh THEN 1 ELSE 0 END) AS so_khop
FROM @kq;

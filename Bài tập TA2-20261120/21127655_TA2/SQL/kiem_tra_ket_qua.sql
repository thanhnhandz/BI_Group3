/* =====================================================================
   Bài tập TA2 – Các câu truy vấn kiểm tra kết quả (mục 6 của báo cáo)
   Chạy SAU khi gói SSIS (Package.dtsx) chạy thành công.
   ===================================================================== */
USE Retail_DDS;
GO

/* 6.1. Tổng hợp theo nguồn: số dòng đọc, nạp Fact, bị loại, doanh thu thuần */
WITH f AS (
    SELECT SourceSystem, COUNT(*) AS NapFact, SUM(NetAmount) AS DoanhThu
    FROM dbo.FactSales
    GROUP BY SourceSystem
),
r AS (
    SELECT SourceSystem, COUNT(*) AS BiLoai
    FROM dbo.ETL_RejectedRows
    GROUP BY SourceSystem
)
SELECT COALESCE(f.SourceSystem, r.SourceSystem)   AS Nguon,
       ISNULL(f.NapFact, 0) + ISNULL(r.BiLoai, 0) AS SoDongDoc,
       ISNULL(f.NapFact, 0)                       AS NapFact,
       ISNULL(r.BiLoai, 0)                        AS BiLoai,
       ISNULL(f.DoanhThu, 0)                      AS DoanhThuThuan
FROM f FULL JOIN r ON f.SourceSystem = r.SourceSystem;

-- Mọi dòng lỗi được ghi trong cùng một lần chạy
SELECT MIN(RejectedAt) AS BatDau, MAX(RejectedAt) AS KetThuc FROM dbo.ETL_RejectedRows;

/* 6.2. Danh sách dòng bị loại và lý do */
SELECT SourceSystem, TransactionNo, RejectReason
FROM dbo.ETL_RejectedRows
ORDER BY CASE SourceSystem WHEN 'ERP' THEN 1 WHEN 'ONLINE' THEN 2 ELSE 3 END,
         TransactionNo;

SELECT SourceSystem, RejectReason, COUNT(*) AS SoDong
FROM dbo.ETL_RejectedRows
GROUP BY SourceSystem, RejectReason
ORDER BY SourceSystem, SoDong DESC;

/* 6.3.1. Không trùng giao dịch (kết quả mong đợi: 0) */
SELECT COUNT(*) - COUNT(DISTINCT TransactionNo) AS SoDongTrung FROM dbo.FactSales;

/* 6.3.2. Ngày POS dd/MM/yyyy đọc đúng: T001 "02/10/2026" -> 20261002 */
SELECT f.TransactionNo, f.DateKey, d.FullDate
FROM dbo.FactSales f JOIN dbo.DimDate d ON d.DateKey = f.DateKey
WHERE f.TransactionNo = 'T001';

/* 6.3.3. Giá POS "100,000" -> 100000 */
SELECT TransactionNo, UnitPrice FROM dbo.FactSales WHERE SourceSystem = 'POS';

/* 6.3.4. Giảm giá % của Online đã quy đổi ra tiền */
SELECT TransactionNo, Quantity, UnitPrice, GrossAmount, DiscountAmount, NetAmount
FROM dbo.FactSales
WHERE SourceSystem = 'ONLINE' AND DiscountAmount > 0;

-- Kiểm tra công thức độ đo trên toàn bảng (kết quả mong đợi: rỗng)
SELECT * FROM dbo.FactSales
WHERE GrossAmount <> Quantity * UnitPrice
   OR NetAmount   <> GrossAmount - DiscountAmount;

/* 6.3.5. Chạy lại an toàn: chạy lại gói rồi đếm (mong đợi 29 / 19 / 31 / 5 / 4) */
SELECT (SELECT COUNT(*) FROM dbo.FactSales)        AS Fact,
       (SELECT COUNT(*) FROM dbo.ETL_RejectedRows) AS Rejected,
       (SELECT COUNT(*) FROM dbo.DimDate)          AS DimDate,
       (SELECT COUNT(*) FROM dbo.DimCustomer)      AS DimCustomer,
       (SELECT COUNT(*) FROM dbo.DimProduct)       AS DimProduct;

/* 6.3.6. Doanh thu theo thành phố và theo danh mục (tổng = 7.920.000) */
SELECT c.City, SUM(f.NetAmount) AS DoanhThu
FROM dbo.FactSales f
JOIN dbo.DimCustomer c ON c.CustomerKey = f.CustomerKey
GROUP BY c.City
ORDER BY DoanhThu DESC;

SELECT p.Category, SUM(f.NetAmount) AS DoanhThu
FROM dbo.FactSales f
JOIN dbo.DimProduct p ON p.ProductKey = f.ProductKey
GROUP BY p.Category
ORDER BY DoanhThu DESC;

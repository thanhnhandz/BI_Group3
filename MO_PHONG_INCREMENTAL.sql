/* =====================================================================
   06 – MÔ PHỎNG NẠP GIA TĂNG (INCREMENTAL LOAD) VÀ SCD LOẠI 2
   Tệp CSV nguồn là dữ liệu tĩnh, nên mọi lần chạy lại pipeline đều "thêm 0 dòng".
   Script này giả lập một ngày có dữ liệu mới để thấy kho xử lý ra sao:
     - 5 giao dịch MỚI (mã SIM0000001 – SIM0000005, ngày 31/12/2024) được thêm vào Stage;
     - 1 khách hàng ĐỔI PHÂN KHÚC (customer_segment – thuộc tính SCD loại 2).
   Kết quả mong đợi sau khi chạy pipeline stage_to_dds:
     - FACT_SALES thêm ĐÚNG 5 dòng (120.000 → 120.005), etl_run_log.rows_loaded = 5;
     - DIM_CUSTOMER của khách đó có 2 phiên bản: cũ (is_current = 0, có expiry_date) và mới (is_current = 1);
     - 120.000 dòng Fact cũ giữ nguyên etl_run_id của lần nạp đầu.
   Giao dịch mô phỏng để trạng thái Pending (vừa phát sinh, chưa thanh toán xong), nên các số đối soát
   theo giao dịch Completed (doanh thu 9.482.650,06; 113.931 đơn) không đổi và pipeline vẫn đối soát 14/14.

   CÁCH DÙNG – đổi giá trị @buoc rồi bấm F5:
     @buoc = 1 : thêm dữ liệu mô phỏng vào Stage
                 → sau đó chạy pipeline stage_to_dds trên Mage.ai (Run@once)
     @buoc = 2 : xem kết quả trên kho
     @buoc = 3 : DỌN DẸP – xóa toàn bộ dữ liệu mô phỏng, đưa Stage và kho về như cũ
                 (các lần chạy pipeline vẫn còn trong meta.etl_run_log – đó là nhật ký kiểm toán thật)
   ===================================================================== */
DECLARE @buoc INT = 2;          -- <<< đổi thành 1, 2 hoặc 3

SET NOCOUNT ON;
DECLARE @ngay_moi DATE = '2024-12-31';
DECLARE @cust NVARCHAR(40), @seg_cu NVARCHAR(100), @seg_moi NVARCHAR(100);

/* ======================= BƯỚC 1: THÊM DỮ LIỆU MÔ PHỎNG ======================= */
IF @buoc = 1
BEGIN
    IF OBJECT_ID('Supermarket_Stage.dbo.mo_phong_backup') IS NOT NULL
       OR EXISTS (SELECT 1 FROM Supermarket_Stage.dbo.stg_sales WHERE transaction_id LIKE 'SIM%')
    BEGIN
        PRINT N'Đã có dữ liệu mô phỏng. Chạy bước 3 (dọn dẹp) trước khi làm lại bước 1.';
        RETURN;
    END;

    -- Chọn 1 khách có một phân khúc duy nhất và đã có giao dịch, cùng một phân khúc khác để đổi sang
    SELECT TOP 1 @cust = customer_id, @seg_cu = MAX(customer_segment)
    FROM Supermarket_Stage.dbo.stg_sales
    GROUP BY customer_id
    HAVING COUNT(DISTINCT customer_segment) = 1
       AND SUM(CASE WHEN quantity = quantity_sold THEN 1 ELSE 0 END) >= 5
    ORDER BY customer_id;

    SELECT TOP 1 @seg_moi = customer_segment
    FROM Supermarket_Stage.dbo.stg_sales
    WHERE customer_segment <> @seg_cu AND customer_segment <> 'None'
    GROUP BY customer_segment ORDER BY customer_segment;

    -- Lưu lại giá trị cũ để bước 3 khôi phục
    SELECT @cust AS customer_id, @seg_cu AS seg_cu, @seg_moi AS seg_moi, SYSDATETIME() AS tao_luc
    INTO Supermarket_Stage.dbo.mo_phong_backup;

    -- 5 giao dịch mới: chép 5 giao dịch hợp lệ (không lỗi số lượng) của chính khách này, đổi mã và ngày
    ;WITH mau AS (
        SELECT TOP 5 *, ROW_NUMBER() OVER (ORDER BY transaction_id) AS rn
        FROM Supermarket_Stage.dbo.stg_sales
        WHERE customer_id = @cust AND quantity = quantity_sold
        ORDER BY transaction_id)
    INSERT INTO Supermarket_Stage.dbo.stg_sales
    SELECT
        'SIM' + RIGHT('0000000' + CAST(rn AS VARCHAR(7)), 7),            -- transaction_id
        @cust, store_id, product_id,
        @ngay_moi, transaction_time, shopping_hour, shopping_period,
        1, N'Tuesday', 1, 12, N'December', 4, 2024,                     -- thứ, tuần ISO, tháng, quý, năm của 31/12/2024
        N'No', N'No', NULL, N'Winter',                                  -- is_weekend, is_holiday, holiday_name, season
        customer_age, customer_gender, customer_marital_status, customer_education, customer_occupation,
        household_size, number_of_children, customer_area_type, customer_region, customer_segment,
        membership_tier, customer_membership_status, loyalty_program_member, customer_since_year,
        store_region, store_city, store_type, store_area_type, store_age_years,
        number_of_checkout_counters, number_of_self_checkout_counters, store_operational_status,
        product_name, product_department, product_category, product_subcategory, brand, brand_type,
        product_type, product_segment, country_of_origin, product_status, unit_cost, regular_price,
        discount_percent, price_difference_from_competitor,
        quantity, quantity_sold, gross_sales, discount_amount, net_sales, sales_revenue, tax_amount,
        cost_of_goods_sold, gross_profit,
        N'Pending',                                                     -- payment_status: chưa thanh toán xong
        payment_method, sales_channel, promotion_active, promotion_type, coupon_used, marketing_channel,
        campaign_response, shopping_mission, return_flag, return_quantity, complaint_flag, complaint_category,
        checkout_wait_time_minutes,
        etl_run_id, SYSDATETIME(), N'MO_PHONG_INCREMENTAL'              -- cột kiểm toán: đánh dấu dòng mô phỏng
    FROM mau;

    -- Khách đổi phân khúc (thuộc tính SCD loại 2) trên mọi dòng của khách
    UPDATE Supermarket_Stage.dbo.stg_sales SET customer_segment = @seg_moi WHERE customer_id = @cust;

    SELECT N'Đã thêm dữ liệu mô phỏng' AS ket_qua,
           (SELECT COUNT(*) FROM Supermarket_Stage.dbo.stg_sales) AS so_dong_stage,
           (SELECT COUNT(*) FROM Supermarket_Stage.dbo.stg_sales WHERE transaction_id LIKE 'SIM%') AS giao_dich_moi,
           @cust AS khach_doi_phan_khuc, @seg_cu AS phan_khuc_cu, @seg_moi AS phan_khuc_moi;
    PRINT N'Bước tiếp theo: chạy pipeline stage_to_dds trên Mage.ai (Run@once), rồi đặt @buoc = 2 và bấm F5.';
END;

/* ======================= BƯỚC 2: XEM KẾT QUẢ TRÊN KHO ======================= */
IF @buoc = 2
BEGIN
    SELECT @cust = customer_id, @seg_cu = seg_cu, @seg_moi = seg_moi FROM Supermarket_Stage.dbo.mo_phong_backup;

    -- 2.1 Lần chạy vừa rồi: Fact thêm bao nhiêu dòng?
    SELECT TOP 1 N'2.1 Lần chạy gần nhất' AS muc, run_id, start_time, end_time, rows_read, rows_loaded AS fact_them_moi, rows_fixed
    FROM Supermarket_DDS.meta.etl_run_log ORDER BY run_id DESC;

    -- 2.2 Fact: 120.000 dòng cũ giữ nguyên, thêm đúng 5 dòng mới mang etl_run_id của lần chạy vừa rồi
    SELECT N'2.2 FACT_SALES' AS muc, COUNT(*) AS tong_dong,
           SUM(CASE WHEN transaction_id LIKE 'SIM%' THEN 1 ELSE 0 END) AS dong_moi,
           MAX(CASE WHEN transaction_id NOT LIKE 'SIM%' THEN etl_run_id END) AS run_nap_dong_cu,
           MAX(CASE WHEN transaction_id LIKE 'SIM%' THEN etl_run_id END)     AS run_nap_dong_moi
    FROM Supermarket_DDS.dbo.FACT_SALES;

    SELECT N'2.3 Giao dịch mới trong Fact' AS muc, f.transaction_id, f.date_key, f.customer_key,
           c.customer_segment AS phan_khuc_tai_ngay_giao_dich, f.net_sales, f.is_completed, f.etl_run_id
    FROM Supermarket_DDS.dbo.FACT_SALES f
    JOIN Supermarket_DDS.dbo.DIM_CUSTOMER c ON c.customer_key = f.customer_key
    WHERE f.transaction_id LIKE 'SIM%' ORDER BY f.transaction_id;

    -- 2.4 SCD loại 2: khách đổi phân khúc có 2 phiên bản
    SELECT N'2.4 DIM_CUSTOMER – SCD loại 2' AS muc, customer_key, customer_id, customer_segment,
           effective_date, expiry_date, is_current, etl_run_id, updated_run_id
    FROM Supermarket_DDS.dbo.DIM_CUSTOMER WHERE customer_id = @cust ORDER BY effective_date;

    -- 2.5 Giao dịch cũ của khách vẫn gắn phiên bản cũ (giữ đúng lịch sử)
    SELECT N'2.5 Giao dịch của khách theo phiên bản' AS muc, c.customer_key, c.customer_segment, c.is_current,
           COUNT(*) AS so_giao_dich
    FROM Supermarket_DDS.dbo.FACT_SALES f
    JOIN Supermarket_DDS.dbo.DIM_CUSTOMER c ON c.customer_key = f.customer_key
    WHERE c.customer_id = @cust
    GROUP BY c.customer_key, c.customer_segment, c.is_current;

    -- 2.6 Đối soát của lần chạy vừa rồi (metadata)
    SELECT N'2.6 Đối soát' AS muc, e.message
    FROM Supermarket_DDS.meta.event_log e
    JOIN Supermarket_DDS.meta.event_type t ON t.event_type_id = e.event_type_id
    WHERE e.run_id = (SELECT MAX(run_id) FROM Supermarket_DDS.meta.etl_run_log)
      AND t.event_type_name IN ('FLOW_END', 'RUN_END') AND e.message LIKE N'%khớp%';
END;

/* ======================= BƯỚC 3: DỌN DẸP ======================= */
IF @buoc = 3
BEGIN
    IF OBJECT_ID('Supermarket_Stage.dbo.mo_phong_backup') IS NULL
    BEGIN
        PRINT N'Không có dữ liệu mô phỏng cần dọn.';
        RETURN;
    END;
    SELECT @cust = customer_id, @seg_cu = seg_cu FROM Supermarket_Stage.dbo.mo_phong_backup;

    BEGIN TRANSACTION;
        -- Kho: xóa giao dịch mô phỏng
        DELETE FROM Supermarket_DDS.dbo.FACT_SALES WHERE transaction_id LIKE 'SIM%';

        -- Kho: bỏ phiên bản mới của khách, mở lại phiên bản cũ
        DELETE FROM Supermarket_DDS.dbo.DIM_CUSTOMER WHERE customer_id = @cust AND effective_date <> '1900-01-01';
        UPDATE Supermarket_DDS.dbo.DIM_CUSTOMER SET expiry_date = '9999-12-31', is_current = 1 WHERE customer_id = @cust;

        -- Snapshot SCD2 của dbt: bỏ bản ghi mới, mở lại bản ghi cũ
        DELETE s FROM Supermarket_DDS.snap.snap_customer s
        WHERE s.customer_id = @cust
          AND s.dbt_valid_from > (SELECT MIN(dbt_valid_from) FROM Supermarket_DDS.snap.snap_customer WHERE customer_id = @cust);
        UPDATE Supermarket_DDS.snap.snap_customer SET dbt_valid_to = NULL WHERE customer_id = @cust;

        -- Stage: xóa dòng mô phỏng ở mọi bảng, khôi phục phân khúc cũ
        DELETE FROM Supermarket_Stage.dbo.stg_sales   WHERE transaction_id LIKE 'SIM%';
        DELETE FROM Supermarket_Stage.dbo.stg_fix_log WHERE transaction_id LIKE 'SIM%';
        DELETE FROM Supermarket_Stage.dbo.stg_reject  WHERE transaction_id LIKE 'SIM%';
        IF OBJECT_ID('Supermarket_Stage.dbo.sales_clean')   IS NOT NULL DELETE FROM Supermarket_Stage.dbo.sales_clean   WHERE transaction_id LIKE 'SIM%';
        IF OBJECT_ID('Supermarket_Stage.dbo.sales_flagged') IS NOT NULL DELETE FROM Supermarket_Stage.dbo.sales_flagged WHERE transaction_id LIKE 'SIM%';
        UPDATE Supermarket_Stage.dbo.stg_sales SET customer_segment = @seg_cu WHERE customer_id = @cust;
        IF OBJECT_ID('Supermarket_Stage.dbo.sales_clean') IS NOT NULL
            UPDATE Supermarket_Stage.dbo.sales_clean SET customer_segment = @seg_cu WHERE customer_id = @cust;
        IF OBJECT_ID('Supermarket_Stage.dbo.customer_current') IS NOT NULL
            UPDATE Supermarket_Stage.dbo.customer_current SET customer_segment = @seg_cu WHERE customer_id = @cust;

        DROP TABLE Supermarket_Stage.dbo.mo_phong_backup;
    COMMIT;

    SELECT N'Đã dọn dẹp' AS ket_qua,
           (SELECT COUNT(*) FROM Supermarket_Stage.dbo.stg_sales) AS so_dong_stage,           -- 120000
           (SELECT COUNT(*) FROM Supermarket_DDS.dbo.FACT_SALES)   AS so_dong_fact,            -- 120000
           (SELECT COUNT(*) FROM Supermarket_DDS.dbo.DIM_CUSTOMER WHERE customer_id = @cust) AS phien_ban_khach; -- 1
    PRINT N'Đã đưa Stage và kho về như cũ. Có thể chạy lại sql/04 và sql/05: mọi dòng phải ✅.';
END;

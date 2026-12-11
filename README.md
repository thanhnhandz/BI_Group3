# Retail BI – Mini project Nhóm 3 (CSC12107)

Hệ thống BI cho chuỗi bán lẻ, dữ liệu Kaggle
[Supermarket](https://www.kaggle.com/datasets/datascikhan/supermarket) (`supermarket_large_dataset.csv`, 120.000 dòng × 323 cột).
Thiết kế chi tiết: `Data Modeling Doc.docx` (mục 5: mô hình đa chiều, mục 6: quy trình nạp DDS và metadata).

Kiến trúc Single DDS (doc mục 4.2):

```
CSV ──Mage.ai──▶ Supermarket_Stage.stg_sales ──dbt──▶ Supermarket_DDS (Star Schema) ──▶ Power BI
   package 1: source_to_stage            package 2: stage_to_dds
                     └────── ghi metadata ETL & kiểm toán vào Supermarket_DDS.meta ──────┘
```

| Giai đoạn | Nội dung | Trạng thái |
|---|---|---|
| 1 | Data Modeling + Source → Staging | ✅ |
| 2 | Staging → DDS + metadata ETL & audit | ✅ |
| 3 | Power BI: semantic model (52 measure) + 3 dashboard + trang khách hàng | ✅ |

## Cấu trúc thư mục

| Đường dẫn | Nội dung |
|---|---|
| `sql/00_create_databases.sql` | Tạo 2 CSDL và login `etl_user` |
| `sql/01_create_stage_tables.sql` | Tạo `stg_sales` (78 cột nguồn + 3 cột kiểm toán) |
| `sql/02_kiem_tra_stage.sql` | Đối chiếu Stage với số liệu trong doc |
| `sql/03_create_metadata_tables.sql` | Schema `meta`: package, data_flow, status, dq_rule, etl_run_log, event_type, event_log (doc mục 6) |
| `sql/04_kiem_tra_dds.sql` | Đối soát DDS (doc 5.10) + câu hỏi kiểm toán (doc 6.6) |
| `sql/05_kiem_chung_nguon.sql` | Tính lại 51 con số khảo sát trong doc bằng SQL trên dữ liệu gốc (`stg_sales`) |
| `sql/06_mo_phong_incremental.sql` | Mô phỏng ngày có dữ liệu mới: 5 giao dịch mới + 1 khách đổi phân khúc (SCD loại 2); có bước dọn dẹp |
| `mage_supermarket/` | Project Mage.ai: pipeline `source_to_stage`, `stage_to_dds` |
| `dbt_supermarket/` | Project dbt: làm sạch R01 – R13, 10 bảng chiều, FACT_SALES, snapshot SCD2, test |
| `scripts/01_kiem_chung_doc.py` | Kiểm chứng 263 con số trong doc trực tiếp trên CSV |
| `powerbi/Supermarket.pbip` | Project Power BI (PBIP): semantic model TMDL + báo cáo PBIR, đọc `Supermarket_DDS` |
| `scripts/02_build_powerbi.py` | Sinh lại toàn bộ `powerbi/` (ghi đè mọi chỉnh sửa làm trong Power BI Desktop) |

## Cài đặt (một lần)

Cần: SQL Server (bật TCP 1433, chế độ đăng nhập Mixed), Docker Desktop, ODBC Driver 17.

1. Tải `supermarket_large_dataset.csv` từ Kaggle, đặt vào thư mục gốc project.
2. Mở `sql/00_create_databases.sql` trong SSMS, **đổi mật khẩu**, chạy (F5).
3. Chép `.env.example` thành `.env`, điền `SQL_PASSWORD` giống mật khẩu ở bước 2.
4. Chạy lần lượt trong SSMS: `sql/01_create_stage_tables.sql`, `sql/03_create_metadata_tables.sql`.
5. Tạo container Mage.ai (chạy trong PowerShell tại thư mục project):

```powershell
docker run -d --name mage_supermarket -p 6789:6789 `
  -v "${PWD}:/home/src" --env-file .env `
  mageai/mageai:latest /app/run_app.sh mage start mage_supermarket

# Image Mage.ai kèm dbt-fabric không tương thích dbt-sqlserver -> cài bản đúng (một lần sau khi tạo container)
docker exec mage_supermarket pip install -r /home/src/mage_supermarket/requirements.txt
```

Các lần sau chỉ cần `docker start mage_supermarket`. Giao diện web: http://localhost:6789.

## Chạy

Chạy theo thứ tự (hoặc trên giao diện web: Pipelines → chọn pipeline → Run@once):

```powershell
# Giai đoạn 1: CSV -> Stage  (~30 giây)
docker exec mage_supermarket bash -c "cd /home/src && mage run mage_supermarket source_to_stage"

# Giai đoạn 2: Stage -> DDS  (~1,5 phút)
docker exec mage_supermarket bash -c "cd /home/src && mage run mage_supermarket stage_to_dds"
```

Sau mỗi giai đoạn, mở file kiểm tra tương ứng trong SSMS và bấm F5: `sql/02_kiem_tra_stage.sql`,
`sql/04_kiem_tra_dds.sql`, `sql/05_kiem_chung_nguon.sql`. Mọi dòng phải là ✅.

### Mô phỏng nạp gia tăng (`sql/06_mo_phong_incremental.sql`)

Tệp CSV là dữ liệu tĩnh nên chạy lại pipeline luôn "thêm 0 dòng". Để thấy kho xử lý dữ liệu mới:

1. Đặt `@buoc = 1`, bấm F5: thêm 5 giao dịch mới (`SIM0000001` – `SIM0000005`, trạng thái Pending) và đổi phân khúc của 1 khách.
2. Chạy pipeline `stage_to_dds`: Fact thêm đúng 5 dòng, khách có 2 phiên bản trong `DIM_CUSTOMER`, đối soát vẫn 14/14.
3. Đặt `@buoc = 2`, bấm F5: xem kết quả.
4. Đặt `@buoc = 3`, bấm F5: dọn dẹp, đưa Stage và kho về 120.000 dòng. Chạy lại `stage_to_dds` để kiểm tra (Fact thêm 0 dòng).

### Pipeline `source_to_stage` (package 1)

| Block | Việc làm |
|---|---|
| `load_supermarket_csv` | Đọc CSV, kiểm tra đủ 78 cột, chỉ giữ 78 cột (R14), giữ nguyên giá trị nguồn |
| `export_to_stage` | Ghi metadata → `TRUNCATE` → nạp toàn bộ vào `stg_sales` → đếm lại (DF01) |

### Pipeline `stage_to_dds` (package 2)

| Block | Việc làm | Metadata |
|---|---|---|
| `start_dds_run` | Mở lần chạy | `etl_run_log`, RUN_START |
| `run_dbt_build` | `dbt build`: làm sạch → bảng chiều → Fact → test | FLOW_START / FLOW_END (DF02 – DF13), DQ_TEST |
| `log_data_quality` | Đếm giao dịch bị loại / sửa theo từng quy tắc | DQ_REJECT, DQ_FIX |
| `reconcile_dds` | DF14: 14 phép đối soát theo doc mục 5.10 | RECONCILE |
| `end_dds_run` | Đóng lần chạy | `etl_run_log`, RUN_END |

### Project dbt (`dbt_supermarket/`)

| Thư mục | Nội dung | CSDL |
|---|---|---|
| `models/clean/` | `sales_flagged` (data firewall), `sales_clean`, `stg_reject`, `stg_fix_log`, `customer_current`, `product_current` | Supermarket_Stage |
| `snapshots/` | `snap_customer`, `snap_product` (SCD loại 2) | Supermarket_DDS.snap |
| `models/dds/` | `DIM_DATE`, `DIM_TIME`, `DIM_CUSTOMER`, `DIM_STORE`, `DIM_PRODUCT`, `DIM_CHANNEL`, `DIM_PAYMENT`, `DIM_PROMOTION`, `DIM_MARKETING`, `DIM_SHOPPING_MISSION`, `FACT_SALES` | Supermarket_DDS.dbo |
| `seeds/` | `us_holidays` – ngày lễ Mỹ cho DIM_DATE | Supermarket_DDS.dbo |
| `tests/` | Đối soát Fact ↔ sales_clean, một phiên bản hiện hành, DIM_DATE đủ ngày, cảnh báo khóa Unknown | – |

Nguyên tắc chính:
- Bảng chiều nạp kiểu UPSERT, khóa đại diện **giữ nguyên** qua các lần chạy; thành viên Unknown có khóa −1.
- FACT_SALES **chỉ thêm** `transaction_id` chưa có → chạy lại không nhân đôi (có UNIQUE index).
- Mọi dòng bị loại / sửa được ghi kèm `rule_id` (→ `meta.dq_rule`) và `etl_run_id` (→ `meta.etl_run_log`).

## Power BI (`powerbi/`)

Mở `powerbi/Supermarket.pbip` bằng Power BI Desktop → **Refresh** (lần đầu chọn *Windows – Use my current
credentials*). Server mặc định `localhost`; đổi ở *Transform data → Edit parameters* (`SqlServer`, `Database`).
Muốn có file .pbix: *File → Save as*.

| Trang | Câu hỏi / KPI (doc mục 2.2 – 2.5) | Nội dung chính |
|---|---|---|
| Dashboard 1 – Hiệu quả bán hàng | S1 – S6 · K01 – K08 | Xu hướng tháng, ma trận Năm › Tháng với MoM / YoY, khu vực, ngành hàng, thứ, kênh |
| Dashboard 2 – Sản phẩm, giá và chiết khấu | P1 – P6 · K09 – K14 | Pareto, cơ cấu danh mục, biên LN, nhóm chiết khấu, xếp hạng và danh sách sản phẩm kém hiệu quả |
| Dashboard 3 – Rủi ro vận hành | O1 – O5 · K15 – K22 | Bảng cảnh báo BR14 (chọn dòng để lọc các biểu đồ khác), giao dịch lỗ, trả hàng, khiếu nại, thanh toán lỗi |
| Phân tích khách hàng | C1 – C11 · K23 – K32 | Khách hoạt động, mua lặp lại, top 10%, khách quay lại 2023 → 2024, phân khúc, nhóm tuổi, buổi, mục đích mua |

Semantic model: 11 bảng (Star Schema, quan hệ 1 – nhiều một chiều), bảng `_Measures` chia thư mục theo nhóm KPI;
mô tả mỗi measure ghi mã KPI / quy tắc nghiệp vụ. Measure tự lọc giao dịch Completed (BR01), trừ K22.
Đã đối chiếu bằng DAX: mọi KPI tổng khớp số trong `ket_qua_kiem_chung.md` (vd. doanh thu 9.482.650,06;
AOV 83,23; Pareto 50,6%; 318 sản phẩm lỗ; cảnh báo Đỏ / Vàng 146 / 817; 73.561 khách; YoY 2024 −0,17%).
O6 (tồn kho) và O7, C4 – phân cụm (bảng AI `ai_anomaly`, `ai_customer_segment`) chưa có vì phần AI chưa triển khai.

## Kiểm chứng số liệu trong doc

```powershell
python scripts/01_kiem_chung_doc.py     # cần pandas; kết quả ghi vào ket_qua_kiem_chung.md
```

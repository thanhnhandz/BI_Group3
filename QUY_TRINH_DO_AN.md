# Quy trình xử lý của đồ án Retail BI và nguồn đối chiếu

Mỗi bước ghi kèm hai nguồn để đối chiếu:

- **Doc**: số mục trong `Data Modeling Doc.docx` (thiết kế).
- **Code**: file và dòng trong project (cài đặt thực tế). Bấm link để mở đúng dòng.

Luồng tổng thể (Doc 4.1, 4.2):

```
CSV ──Mage.ai──▶ Supermarket_Stage.stg_sales ──dbt──▶ Supermarket_DDS (Star Schema) ──▶ Power BI
     pipeline 1: source_to_stage           pipeline 2: stage_to_dds
                 └──── ghi metadata ETL và kiểm toán vào Supermarket_DDS.meta ────┘
```

---

## Giai đoạn 0. Khảo sát và thiết kế

| Bước | Nội dung | Doc | Code / bằng chứng |
|---|---|---|---|
| 0.1 | Khảo sát nguồn: 120.000 dòng × 323 cột | 3.1, 3.2, 3.4, 3.5 | [scripts/01_kiem_chung_doc.py](scripts/01_kiem_chung_doc.py) kiểm chứng 263 con số; [sql/05_kiem_chung_nguon.sql](sql/05_kiem_chung_nguon.sql) tính lại 51 con số bằng SQL |
| 0.2 | Đánh giá chất lượng dữ liệu | 3.6 | [ket_qua_kiem_chung.md](ket_qua_kiem_chung.md) |
| 0.3 | Chọn 78 cột đưa vào Stage, bỏ cột không nhất quán (R14) | 3.3 | [stage_helpers.py:14](mage_supermarket/utils/stage_helpers.py#L14) (`STAGE_COLUMNS`) |
| 0.4 | KPI K01 – K32 | 2.5 | [02_build_powerbi.py:348](scripts/02_build_powerbi.py#L348) (các measure) |
| 0.5 | Quy tắc nghiệp vụ BR01 – BR19 | 2.6 | Ví dụ BR09 ở [fact_sales.sql:43](dbt_supermarket/models/dds/fact_sales.sql#L43), BR07 / BR08 ở [sales_clean.sql:79-80](dbt_supermarket/models/clean/sales_clean.sql#L79-L80) |
| 0.6 | Quy tắc làm sạch R01 – R14 | 3.7, 6.4.2 | [03_create_metadata_tables.sql:145](sql/03_create_metadata_tables.sql#L145) (bảng `meta.dq_rule` và 14 dòng khởi tạo) |
| 0.7 | Kiến trúc Single DDS, các vùng lưu trữ, công cụ | 4.2, 4.3, 4.5 | [README.md](README.md) |
| 0.8 | Grain: 1 dòng = 1 giao dịch; Bus matrix; chọn Star schema | 5.1, 5.2, 5.3 | [fact_sales.sql:2](dbt_supermarket/models/dds/fact_sales.sql#L2) |
| 0.9 | Thiết kế Fact, 10 bảng chiều, phân cấp | 5.4, 5.5, 5.6 | [models/dds/](dbt_supermarket/models/dds/) |
| 0.10 | Khóa đại diện, SCD, thành viên Unknown = −1 | 5.5.1, 5.7 | [naming_and_keys.sql:34](dbt_supermarket/macros/naming_and_keys.sql#L34) (`surrogate_key`) |
| 0.11 | Ánh xạ Stage → DDS | 5.9 | Các model trong [models/dds/](dbt_supermarket/models/dds/) |
| 0.12 | Thiết kế metadata: 7 bảng, 14 data flow | 6.2 – 6.5 | [03_create_metadata_tables.sql](sql/03_create_metadata_tables.sql) |

---

## Giai đoạn 1. Cài đặt (một lần)

| Bước | Nội dung | Doc | Code |
|---|---|---|---|
| 1.1 | Tạo 2 database và login `etl_user` | 4.3 | [sql/00_create_databases.sql](sql/00_create_databases.sql) |
| 1.2 | Tạo `stg_sales`: 78 cột nguồn + 3 cột kiểm toán | 4.3, 6.5.4 | [01_create_stage_tables.sql:23](sql/01_create_stage_tables.sql#L23); cột kiểm toán ở [dòng 113](sql/01_create_stage_tables.sql#L113) |
| 1.3 | Tạo schema `meta` và dữ liệu danh mục | 6.3 – 6.5 | `status` [dòng 17](sql/03_create_metadata_tables.sql#L17), `package` [dòng 37](sql/03_create_metadata_tables.sql#L37), `etl_run_log` [dòng 60](sql/03_create_metadata_tables.sql#L60), `data_flow` [dòng 95](sql/03_create_metadata_tables.sql#L95), `dq_rule` [dòng 145](sql/03_create_metadata_tables.sql#L145), `event_type` [dòng 188](sql/03_create_metadata_tables.sql#L188), `event_log` [dòng 213](sql/03_create_metadata_tables.sql#L213) |
| 1.4 | Kết nối SQL Server bằng thông tin trong `.env` | 4.5 | [stage_helpers.py:62](mage_supermarket/utils/stage_helpers.py#L62) |

---

## Giai đoạn 2. Pipeline 1 `source_to_stage` (CSV → Stage)

Cấu trúc pipeline: [source_to_stage/metadata.yaml](mage_supermarket/pipelines/source_to_stage/metadata.yaml). Doc 4.3 (Stage nạp lại toàn bộ), 6.1, 6.6.

### Block 1 `load_supermarket_csv` (Extract)

| Bước | Nội dung | Code |
|---|---|---|
| 2.1 | Kiểm tra đủ 78 cột, thiếu thì dừng | [load_supermarket_csv.py:32](mage_supermarket/data_loaders/load_supermarket_csv.py#L32) |
| 2.2 | Đọc mọi cột dạng chữ; chỉ ô trống là NULL, giữ nguyên chữ "None" | [dòng 39-41](mage_supermarket/data_loaders/load_supermarket_csv.py#L39-L41) |
| 2.3 | Chuyển kiểu số, ngày, giờ; giá trị lạ thì dừng | [dòng 44-50](mage_supermarket/data_loaders/load_supermarket_csv.py#L44-L50) |
| 2.4 | Cố ý **không** làm sạch ở bước này (để dbt làm) | Chú thích đầu file [dòng 1-9](mage_supermarket/data_loaders/load_supermarket_csv.py#L1-L9) |

### Block 2 `export_to_stage` (Load)

| Bước | Nội dung | Doc | Code |
|---|---|---|---|
| 2.5 | Mở lần chạy: `etl_run_log` (Running) + `RUN_START` | 6.6 | [export_to_stage.py:32](mage_supermarket/data_exporters/export_to_stage.py#L32) |
| 2.6 | `FLOW_START` cho DF01 | 6.6 | [dòng 33](mage_supermarket/data_exporters/export_to_stage.py#L33) |
| 2.7 | Gắn 3 cột kiểm toán | 6.5.4 | [dòng 37-39](mage_supermarket/data_exporters/export_to_stage.py#L37-L39) |
| 2.8 | **TRUNCATE** rồi nạp lại toàn bộ, ghi theo khối 10.000 dòng | 4.3 | [dòng 51-56](mage_supermarket/data_exporters/export_to_stage.py#L51-L56) |
| 2.9 | Đếm lại số dòng, so với số dòng đã đọc | 6.6 | [dòng 57-59](mage_supermarket/data_exporters/export_to_stage.py#L57-L59) |
| 2.10 | `FLOW_END` + đóng lần chạy (Success / Failed) | 6.6 | Phần cuối [export_to_stage.py](mage_supermarket/data_exporters/export_to_stage.py) |

---

## Giai đoạn 3. Pipeline 2 `stage_to_dds` (Stage → DDS)

Cấu trúc pipeline: [stage_to_dds/metadata.yaml](mage_supermarket/pipelines/stage_to_dds/metadata.yaml). Doc 6.1 (quy trình nạp DDS), 6.6 (cách ghi metadata).

### Block 1 `start_dds_run`

| Bước | Nội dung | Code |
|---|---|---|
| 3.1 | Stage rỗng thì dừng | [start_dds_run.py:18](mage_supermarket/custom/start_dds_run.py#L18) |
| 3.2 | Mở lần chạy, lấy `run_id` và CET | [start_dds_run.py:20](mage_supermarket/custom/start_dds_run.py#L20) |

### Block 2 `run_dbt_build`: gọi dbt

Lệnh gọi: [run_dbt_build.py:53](mage_supermarket/custom/run_dbt_build.py#L53). Bảng ánh xạ model dbt → data flow DF02 – DF13: [dòng 25](mage_supermarket/custom/run_dbt_build.py#L25).

| Bước | Nội dung | Doc | Code |
|---|---|---|---|
| 3.3 | `on-run-start`: gỡ khóa ngoại của Fact | 5.7 | [dbt_project.yml:16](dbt_supermarket/dbt_project.yml#L16), [star_constraints.sql:12](dbt_supermarket/macros/star_constraints.sql#L12) |
| 3.4 | Seed lịch ngày lễ Mỹ (không dùng cờ lễ của nguồn) | 3.5, 5.5.2 | [seeds/us_holidays.csv](dbt_supermarket/seeds/us_holidays.csv) |

**Làm sạch DF02 (data firewall: loại / cho qua / sửa).** Doc 3.7, 6.4. Lý thuyết: Lesson 4 (Data integration).

| Bước | Nội dung | Code |
|---|---|---|
| 3.5 | Đánh dấu dòng trùng (R02) | [sales_flagged.sql:11](dbt_supermarket/models/clean/sales_flagged.sql#L11) |
| 3.6 | Tính giá trị sửa cho R05 (quantity bị phóng đại) | [sales_flagged.sql:17-29](dbt_supermarket/models/clean/sales_flagged.sql#L17-L29) |
| 3.7 | Gắn quy tắc loại theo thứ tự R01 → R02 → R03 → R04 → R06 | [sales_flagged.sql:34-43](dbt_supermarket/models/clean/sales_flagged.sql#L34-L43) |
| 3.8 | Ghi dòng bị loại vào `stg_reject` (ghi nối thêm). Doc 6.4.3 | [stg_reject.sql:5](dbt_supermarket/models/clean/stg_reject.sql#L5) |
| 3.9 | `sales_clean`: chỉ giữ dòng hợp lệ | [sales_clean.sql:10](dbt_supermarket/models/clean/sales_clean.sql#L10) |
| 3.10 | R08: danh mục con trùng tên | [sales_clean.sql:13](dbt_supermarket/models/clean/sales_clean.sql#L13) |
| 3.11 | R10: giá trị thiếu → Unknown; R13: nhóm tuổi | [sales_clean.sql:32-36](dbt_supermarket/models/clean/sales_clean.sql#L32-L36) |
| 3.12 | R07: chiết khấu về thang 0 – 1; nhóm chiết khấu | [sales_clean.sql:76-80](dbt_supermarket/models/clean/sales_clean.sql#L76-L80) |
| 3.13 | R11: Yes/No → 1/0; R12: tạo `is_completed` | [sales_clean.sql:98-100](dbt_supermarket/models/clean/sales_clean.sql#L98-L100) |
| 3.14 | Ghi từng giá trị bị sửa vào `stg_fix_log` (R05, R08, R09, R10). Doc 6.4.3 | [stg_fix_log.sql:25-50](dbt_supermarket/models/clean/stg_fix_log.sql#L25-L50) |
| 3.15 | Lấy thuộc tính hiện tại của khách / sản phẩm | [customer_current.sql:13](dbt_supermarket/models/clean/customer_current.sql#L13), [product_current.sql](dbt_supermarket/models/clean/product_current.sql) |

**Snapshot SCD2.** Doc 5.7.

| Bước | Nội dung | Code |
|---|---|---|
| 3.16 | Khách hàng: theo dõi phân khúc, hạng, trạng thái hội viên, tham gia chương trình thân thiết | [snap_customer.sql:9-10](dbt_supermarket/snapshots/snap_customer.sql#L9-L10) |
| 3.17 | Sản phẩm: theo dõi giá vốn, giá niêm yết, chiết khấu, trạng thái | [snap_product.sql:8-9](dbt_supermarket/snapshots/snap_product.sql#L8-L9) |

**Bảng chiều DF03 – DF12.** Doc 5.5, 5.7.

| Bước | Nội dung | Doc | Code |
|---|---|---|---|
| 3.18 | `DIM_DATE`: 731 ngày, khóa `yyyymmdd`, dựng lại toàn bộ | 5.5.2 | [dim_date.sql:7](dbt_supermarket/models/dds/dim_date.sql#L7) |
| 3.19 | `DIM_CUSTOMER`: upsert + SCD2, hiệu lực 1900-01-01 → 9999-12-31, thành viên Unknown | 5.5.3 | [dim_customer.sql:7](dbt_supermarket/models/dds/dim_customer.sql#L7), [dòng 20-21](dbt_supermarket/models/dds/dim_customer.sql#L20-L21), [dòng 32](dbt_supermarket/models/dds/dim_customer.sql#L32) |
| 3.20 | `DIM_STORE` (SCD1) | 5.5.4 | [dim_store.sql](dbt_supermarket/models/dds/dim_store.sql) |
| 3.21 | `DIM_PRODUCT`: upsert + SCD2 | 5.5.5 | [dim_product.sql](dbt_supermarket/models/dds/dim_product.sql) |
| 3.22 | Các bảng chiều nhỏ: time, channel, payment, promotion, marketing, shopping_mission | 5.5.6 | [models/dds/](dbt_supermarket/models/dds/) |
| 3.23 | Khóa đại diện ổn định qua các lần chạy | 5.7 | [naming_and_keys.sql:14-42](dbt_supermarket/macros/naming_and_keys.sql#L14-L42) |
| 3.24 | Cột kiểm toán của bảng chiều | 6.5.4 | [naming_and_keys.sql](dbt_supermarket/macros/naming_and_keys.sql) (macro `dim_audit_columns`) |

**Bảng Fact DF13.** Doc 5.4, 5.9; nạp không trùng khi chạy lại: Doc 4.6.

| Bước | Nội dung | Code |
|---|---|---|
| 3.25 | Insert-only: chỉ thêm `transaction_id` chưa có | [fact_sales.sql:19](dbt_supermarket/models/dds/fact_sales.sql#L19) |
| 3.26 | Tạo `sales_key` | [fact_sales.sql:22-25](dbt_supermarket/models/dds/fact_sales.sql#L22-L25) |
| 3.27 | Tra khóa SCD2 theo ngày giao dịch; không tìm thấy → −1 | [fact_sales.sql:55](dbt_supermarket/models/dds/fact_sales.sql#L55), [dòng 58](dbt_supermarket/models/dds/fact_sales.sql#L58) |
| 3.28 | Cờ `is_loss_making` (BR09) | [fact_sales.sql:43](dbt_supermarket/models/dds/fact_sales.sql#L43) |
| 3.29 | Cột kiểm toán `etl_run_id`, `load_date` | [fact_sales.sql:47](dbt_supermarket/models/dds/fact_sales.sql#L47) |
| 3.30 | Chỉ mục UNIQUE trên `transaction_id` | [fact_sales.sql:13](dbt_supermarket/models/dds/fact_sales.sql#L13) |

**Kiểm thử và ràng buộc.** Doc 5.10.

| Bước | Nội dung | Code |
|---|---|---|
| 3.31 | Test khai báo (unique, not_null, quan hệ khóa…) | [models/dds/schema.yml](dbt_supermarket/models/dds/schema.yml), [models/clean/schema.yml](dbt_supermarket/models/clean/schema.yml) |
| 3.32 | 4 test viết riêng | [assert_one_current_version.sql](dbt_supermarket/tests/assert_one_current_version.sql), [assert_fact_matches_sales_clean.sql](dbt_supermarket/tests/assert_fact_matches_sales_clean.sql), [assert_dim_date_complete.sql](dbt_supermarket/tests/assert_dim_date_complete.sql), [warn_unknown_keys_in_fact.sql](dbt_supermarket/tests/warn_unknown_keys_in_fact.sql) |
| 3.33 | `on-run-end`: tạo lại khóa chính và khóa ngoại | [dbt_project.yml:18](dbt_supermarket/dbt_project.yml#L18), [star_constraints.sql:22](dbt_supermarket/macros/star_constraints.sql#L22) |

**Ghi metadata sau khi dbt chạy.** Doc 6.6.

| Bước | Nội dung | Code |
|---|---|---|
| 3.34 | Đọc kết quả `run_results.json` của dbt | [run_dbt_build.py:58](mage_supermarket/custom/run_dbt_build.py#L58) |
| 3.35 | Mỗi test → sự kiện `DQ_TEST` | [run_dbt_build.py:72](mage_supermarket/custom/run_dbt_build.py#L72) |
| 3.36 | Mỗi data flow → `FLOW_END` hoặc `ERROR`; chỉ khi thành công mới `LSET = CET` | [run_dbt_build.py:93](mage_supermarket/custom/run_dbt_build.py#L93), [etl_metadata.py:65-72](mage_supermarket/utils/etl_metadata.py#L65-L72) |
| 3.37 | dbt lỗi → `fail_run` và dừng pipeline | [run_dbt_build.py:96-102](mage_supermarket/custom/run_dbt_build.py#L96-L102), [etl_metadata.py:86](mage_supermarket/utils/etl_metadata.py#L86) |

### Block 3 `log_data_quality`

Doc 6.4, 6.6.

| Bước | Nội dung | Code |
|---|---|---|
| 3.38 | Đếm dòng bị loại theo từng quy tắc → `DQ_REJECT` | [log_data_quality.py:27](mage_supermarket/custom/log_data_quality.py#L27) |
| 3.39 | Đếm dòng bị sửa theo từng quy tắc → `DQ_FIX` | [log_data_quality.py:29](mage_supermarket/custom/log_data_quality.py#L29) |
| 3.40 | Quy tắc chuyển đổi R07, R11, R12, R13: số dòng = số dòng `sales_clean` | [log_data_quality.py:18](mage_supermarket/custom/log_data_quality.py#L18) |

### Block 4 `reconcile_dds` (DF14): 14 phép đối soát

Doc 5.10 (danh sách phép đối soát), 6.7 (kết quả chạy thực tế). Danh sách trong code: [reconcile_dds.py:17-54](mage_supermarket/custom/reconcile_dds.py#L17-L54).

1. Số dòng Fact = số dòng Stage − số dòng bị loại
2. `transaction_id` không trùng
3. Tổng `net_sales` của đơn Completed = 9.482.650,06
4. Tổng `gross_profit` của đơn Completed = 3.574.128,31
5. Số đơn Completed = 113.931
6. Tổng `net_sales` của Fact = tổng của `sales_clean`
7. Công thức net = gross − discount (lệch ≤ 0,02)
8. Công thức lãi gộp = net − giá vốn
9. Không có khóa ngoại mồ côi
10. Số giao dịch dùng khóa Unknown
11. Mỗi khách có đúng 1 phiên bản hiện hành
12. Mỗi sản phẩm có đúng 1 phiên bản hiện hành
13. `DIM_DATE` đủ 731 ngày
14. Tỷ lệ % đơn Completed

### Block 5 `end_dds_run`

| Bước | Nội dung | Code |
|---|---|---|
| 3.41 | Đếm số dòng Fact của lần chạy, đóng lần chạy kèm thông điệp tổng kết | [end_dds_run.py:16-21](mage_supermarket/custom/end_dds_run.py#L16-L21) |

---

## Giai đoạn 4. Kiểm tra bằng SSMS

| File | Kiểm tra | Doc |
|---|---|---|
| [sql/02_kiem_tra_stage.sql](sql/02_kiem_tra_stage.sql) | Stage khớp số liệu khảo sát | 3.5, 3.6 |
| [sql/04_kiem_tra_dds.sql](sql/04_kiem_tra_dds.sql) | Đối soát DDS và câu hỏi kiểm toán | 5.10, 6.6 |
| [sql/05_kiem_chung_nguon.sql](sql/05_kiem_chung_nguon.sql) | Tính lại 51 con số khảo sát bằng SQL | 3.5, 3.9 |

---

## Giai đoạn 5. Mô phỏng nạp gia tăng

File: [sql/06_mo_phong_incremental.sql](sql/06_mo_phong_incremental.sql). Doc 5.7 (SCD2), 4.6 (chạy lại không trùng).

| Bước | Nội dung | Code |
|---|---|---|
| 5.1 | Thêm 5 giao dịch mới và đổi phân khúc 1 khách | [dòng 28](sql/06_mo_phong_incremental.sql#L28) (`@buoc = 1`) |
| 5.2 | Chạy pipeline `stage_to_dds` | |
| 5.3 | Kiểm tra: Fact +5 dòng, khách có 2 phiên bản, đối soát 14/14 | [dòng 95](sql/06_mo_phong_incremental.sql#L95) (`@buoc = 2`) |
| 5.4 | Dọn dẹp, đưa dữ liệu về như cũ | [dòng 138](sql/06_mo_phong_incremental.sql#L138) (`@buoc = 3`) |

---

## Giai đoạn 6. Power BI

Script sinh project: [scripts/02_build_powerbi.py](scripts/02_build_powerbi.py). Doc 2.2, 2.3, 2.5, 2.6, 4.1, 5.6.

| Bước | Nội dung | Code |
|---|---|---|
| 6.1 | Power Query đọc bảng DDS, bỏ cột kiểm toán | [02_build_powerbi.py:57](scripts/02_build_powerbi.py#L57) |
| 6.2 | 52 measure theo KPI và quy tắc nghiệp vụ (BR01: chỉ tính Completed) | [02_build_powerbi.py:348](scripts/02_build_powerbi.py#L348); kết quả: [_Measures.tmdl](powerbi/Supermarket.SemanticModel/definition/tables/_Measures.tmdl) |
| 6.3 | Quan hệ Fact → 10 bảng chiều | [02_build_powerbi.py:584](scripts/02_build_powerbi.py#L584); kết quả: [relationships.tmdl](powerbi/Supermarket.SemanticModel/definition/relationships.tmdl) |
| 6.4 | 4 trang: Dashboard 1 (S1 – S6), Dashboard 2 (P1 – P6), Dashboard 3 (O1 – O5), Khách hàng (C1 – C11) | [02_build_powerbi.py:674](scripts/02_build_powerbi.py#L674); kết quả: [pages/](powerbi/Supermarket.Report/definition/pages/) |

---

## Tra nhanh theo câu hỏi thường gặp

| Câu hỏi | Doc | Code |
|---|---|---|
| Vì sao chọn Single DDS? | 4.2 | |
| Grain của Fact là gì? | 5.1, 5.4 | [fact_sales.sql:2](dbt_supermarket/models/dds/fact_sales.sql#L2) |
| SCD2 làm thế nào? | 5.7 | [snap_customer.sql](dbt_supermarket/snapshots/snap_customer.sql), [dim_customer.sql:20-21](dbt_supermarket/models/dds/dim_customer.sql#L20-L21), [fact_sales.sql:55](dbt_supermarket/models/dds/fact_sales.sql#L55) |
| Khóa đại diện có bị đổi khi chạy lại không? | 5.7 | [naming_and_keys.sql:34](dbt_supermarket/macros/naming_and_keys.sql#L34) |
| Lỗi giữa chừng, chạy lại có trùng hoặc mất dữ liệu không? | 4.3, 4.6 | Stage: [export_to_stage.py:51](mage_supermarket/data_exporters/export_to_stage.py#L51); bảng chiều: `unique_key` trong [dim_customer.sql:7](dbt_supermarket/models/dds/dim_customer.sql#L7); Fact: [fact_sales.sql:13](dbt_supermarket/models/dds/fact_sales.sql#L13), [dòng 19](dbt_supermarket/models/dds/fact_sales.sql#L19); bằng chứng: [reconcile_dds.py](mage_supermarket/custom/reconcile_dds.py) |
| Làm sao biết pipeline / bước nào lỗi? | 6.5.1, 6.5.3, 6.6 | Bảng `meta.etl_run_log`, `meta.data_flow`, `meta.event_log`; ghi bởi [etl_metadata.py](mage_supermarket/utils/etl_metadata.py) |
| Dữ liệu bẩn xử lý ra sao? | 3.6, 3.7, 6.4 | [sales_flagged.sql](dbt_supermarket/models/clean/sales_flagged.sql), [sales_clean.sql](dbt_supermarket/models/clean/sales_clean.sql), [stg_reject.sql](dbt_supermarket/models/clean/stg_reject.sql), [stg_fix_log.sql](dbt_supermarket/models/clean/stg_fix_log.sql) |
| Số liệu trên dashboard có đúng không? | 5.10, 6.7 | [reconcile_dds.py](mage_supermarket/custom/reconcile_dds.py), [sql/04_kiem_tra_dds.sql](sql/04_kiem_tra_dds.sql) |
| Metadata gồm những gì? | 6.2 – 6.5 | [03_create_metadata_tables.sql](sql/03_create_metadata_tables.sql) |

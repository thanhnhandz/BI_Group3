# Kết quả kiểm chứng số liệu trong Data Modeling Doc

Nguồn: `supermarket_large_dataset.csv` (120,000 dòng × 326 cột). Tạo bởi `scripts/01_kiem_chung_doc.py`.

**Tổng: 263 con số** – ✅ khớp: **263** · ✅* khớp nhưng doc cần ghi rõ nền tính: **0** · ❌ lệch: **0**

Nền mặc định của mục 3.9: giao dịch Completed, sau khi sửa 1.200 dòng lỗi (R05, BR01).

## Toàn bộ kết quả

### Mục 3.1

| | Nội dung | Doc ghi | Tính ra | Ghi chú |
|---|---|---|---|---|
| ✅ | Số dòng | 120.000 | 120.000 |  |
| ✅ | Số cột | 323 | 323 |  |
| ✅ | Ngày đầu | 2023-01-01 | 2023-01-01 |  |
| ✅ | Ngày cuối | 2024-12-30 | 2024-12-30 |  |
| ✅ | Số ngày có giao dịch | 730 | 730 |  |
| ✅ | Số dòng năm 2023 | 60.045 | 60.045 |  |
| ✅ | Số dòng năm 2024 | 59.955 | 59.955 |  |
| ✅ | country chỉ có USA | USA | USA |  |
| ✅ | Số khu vực cửa hàng | 5 | 5 |  |
| ✅ | Số giao dịch (transaction_id khác nhau) | 120.000 | 120.000 |  |
| ✅ | Completed | 113.931 | 113.931 |  |
| ✅ | Pending | 3.633 | 3.633 |  |
| ✅ | Failed | 2.436 | 2.436 |  |
| ✅ | Completed % | 94,94 | 94,94 |  |
| ✅ | Pending % | 3,03 | 3,03 |  |
| ✅ | Failed % | 2,03 | 2,03 |  |
| ✅ | Số cửa hàng | 200 | 200 |  |
| ✅ | Số sản phẩm | 5.000 | 5.000 |  |
| ✅ | Số khách hàng | 75.799 | 75.799 |  |
| ✅ | Số ngành hàng | 11 | 11 |  |
| ✅ | Số danh mục | 45 | 45 |  |
| ✅ | Số danh mục con (tên khác nhau) | 140 | 140 |  |
| ✅ | Số thương hiệu | 130 | 130 |  |
| ✅ | Dòng trùng hoàn toàn | 0 | 0 |  |
| ✅ | Số cột có giá trị thiếu | 28 | 28 |  |

### Mục 3.3

| | Nội dung | Doc ghi | Tính ra | Ghi chú |
|---|---|---|---|---|
| ✅ | customer_age min – max | 18 – 85 | 18 – 85 |  |
| ✅ | customer_gender | Female,Male,Other | Female,Male,Other |  |
| ✅ | Số giá trị customer_marital_status | 4 | 4 |  |
| ✅ | Số giá trị customer_education | 4 | 4 |  |
| ✅ | customer_education thiếu % | 6,91 | 6,91 |  |
| ✅ | Số giá trị customer_occupation | 9 | 9 |  |
| ✅ | customer_occupation thiếu % | 3,04 | 3,04 |  |
| ✅ | household_size min – max | 1 – 6 | 1 – 6 |  |
| ✅ | number_of_children min – max | 0 – 5 | 0 – 5 |  |
| ✅ | Số giá trị customer_area_type | 3 | 3 |  |
| ✅ | Số vùng customer_region | 5 | 5 |  |
| ✅ | customer_region ≠ store_region (% giao dịch) | 80,1 | 80,1 |  |
| ✅ | Số giá trị customer_segment | 8 | 8 |  |
| ✅ | membership_tier | Bronze,Gold,Platinum,Silver | Bronze,Gold,Platinum,Silver |  |
| ✅ | membership_tier trùng loyalty_tier (% dòng) | 100,0 | 100,0 |  |
| ✅ | customer_membership_status thiếu % | 10,07 | 10,07 |  |
| ✅ | loyalty_program_member = Yes (% giao dịch) | 70,0 | 70,0 | nền mọi dòng |
| ✅ | customer_since_year min – max | 2.010 – 2.023 | 2.010 – 2.023 |  |
| ✅ | Số cửa hàng khu vực Central | 36 | 36 |  |
| ✅ | Số cửa hàng khu vực East | 50 | 50 |  |
| ✅ | Số cửa hàng khu vực North | 36 | 36 |  |
| ✅ | Số cửa hàng khu vực South | 44 | 44 |  |
| ✅ | Số cửa hàng khu vực West | 34 | 34 |  |
| ✅ | Số cửa hàng loại Supermarket | 74 | 74 |  |
| ✅ | Số cửa hàng loại Neighborhood Store | 52 | 52 |  |
| ✅ | Số cửa hàng loại Hypermarket | 31 | 31 |  |
| ✅ | Số cửa hàng loại Express Store | 27 | 27 |  |
| ✅ | Số cửa hàng loại Wholesale Store | 16 | 16 |  |
| ✅ | store_city | City A,City B,City C,City D,City E | City A,City B,City C,City D,City E |  |
| ✅ | store_age_years min – max | 1 – 29 | 1 – 29 |  |
| ✅ | Cửa hàng Open | 192 | 192 |  |
| ✅ | Cửa hàng Temporarily Closed | 6 | 6 |  |
| ✅ | Cửa hàng Under Renovation | 2 | 2 |  |
| ✅ | product_name dạng Product_xxxx (% dòng) | 100,0 | 100,0 |  |
| ✅ | brand_type | Generic,National,Premium,Store Brand | Generic,National,Premium,Store Brand |  |
| ✅ | product_type | Fresh,Frozen,Non-Perishable,Perishable | Fresh,Frozen,Non-Perishable,Perishable |  |
| ✅ | product_segment | Budget,Premium,Standard | Budget,Premium,Standard |  |
| ✅ | country_of_origin | Domestic,Imported | Domestic,Imported |  |
| ✅ | product_status | Active,Clearance,Discontinued | Active,Clearance,Discontinued |  |
| ✅ | discount_percent: các mức | 0,5,10,15,20,25,30,40,50 | 0,5,10,15,20,25,30,40,50 |  |
| ✅ | price_difference_from_competitor min – max | -15,27 – 21,87 | -15,27 – 21,87 |  |
| ✅ | shopping_period khớp ranh giới giờ (số dòng sai) | 0 | 0 |  |
| ✅ | day_of_week: 0 = Monday (số dòng sai) | 0 | 0 |  |
| ✅ | day_name khớp ngày (số dòng sai) | 0 | 0 |  |
| ✅ | month/quarter/year khớp ngày (số dòng sai) | 0 | 0 |  |
| ✅ | Số ngày lễ (holiday_name) | 9 | 9 |  |
| ✅ | Số phương thức thanh toán | 6 | 6 |  |
| ✅ | sales_channel | Click and Collect,Home Delivery,In Store,Mobile App,Website | Click and Collect,Home Delivery,In Store,Mobile App,Website |  |
| ✅ | Số promotion_type (gồm No Promotion) | 8 | 8 |  |
| ✅ | promotion_active nhất quán với promotion_type (số dòng sai) | 0 | 0 |  |
| ✅ | coupon_used = Yes % | 14,0 | 14,0 | nền mọi dòng |
| ✅ | Số marketing_channel (gồm No Campaign) | 8 | 8 |  |
| ✅ | Số mức campaign_response | 4 | 4 |  |
| ✅ | Số giá trị shopping_mission | 7 | 7 |  |
| ✅ | Số dòng có trả hàng | 3.673 | 3.673 |  |
| ✅ | Số dòng có khiếu nại | 3.571 | 3.571 |  |
| ✅ | checkout_wait_time_minutes trung bình | 5,23 | 5,23 | nền Completed |

### Mục 3.4

| | Nội dung | Doc ghi | Tính ra | Ghi chú |
|---|---|---|---|---|
| ✅ | Thuộc tính ổn định của khách hàng (14 cột kiểm tra): số mã vi phạm | 0 | 0 |  |
| ✅ | Thuộc tính ổn định của cửa hàng (8 cột kiểm tra): số mã vi phạm | 0 | 0 |  |
| ✅ | Thuộc tính ổn định của sản phẩm (14 cột kiểm tra): số mã vi phạm | 0 | 0 |  |
| ✅ | customer_lifetime_value thay đổi theo dòng (có khách bị thay đổi) | True | True |  |
| ✅ | customer_churn_risk thay đổi theo dòng (có khách bị thay đổi) | True | True |  |
| ✅ | % khách có 1 giao dịch | 59,8 | 59,8 | nền Completed |
| ✅ | % khách có 2 – 8 giao dịch | 40,2 | 40,2 | nền Completed |
| ✅ | Số giao dịch tối đa của 1 khách | 8 | 8 | nền Completed |
| ✅ | TB giao dịch mỗi cửa hàng | 570 | 570 | nền Completed |
| ✅ | TB giao dịch mỗi cửa hàng – tháng (khoảng) | 24 | 24 | nền Completed |
| ✅ | TB giao dịch mỗi sản phẩm | 24 | 24 | nền mọi dòng |
| ✅ | % khách mua lặp lại mua ở ≥ 2 cửa hàng | 99,6 | 99,6 |  |
| ✅ | Danh mục con trùng tên ở ≥ 2 danh mục | Cereal,Lotion,Shampoo,Sparkling Water | Cereal,Lotion,Shampoo,Sparkling Water |  |
| ✅ | Category → Department: số danh mục vi phạm | 0 | 0 |  |
| ✅ | Số thành phố có cửa hàng ở cả 5 khu vực | 5 | 5 |  |
| ✅ | Số basket_id | 45.500 | 45.500 |  |
| ✅ | Số giỏ chứa giao dịch của nhiều cửa hàng | 34.523 | 34.523 |  |
| ✅ | Số giỏ khác cửa hàng hoặc khác khách hoặc khác ngày | 34.583 | 34.583 |  |
| ✅ | Số employee_id | 500 | 500 |  |
| ✅ | Số mã nhân viên có role/store thay đổi | 500 | 500 |  |
| ✅ | Số promotion_id | 500 | 500 |  |
| ✅ | Số mã khuyến mãi có promotion_type thay đổi | 500 | 500 |  |
| ✅ | Số campaign_id | 100 | 100 |  |
| ✅ | Số mã chiến dịch có marketing_channel thay đổi | 100 | 100 |  |

### Mục 3.5

| | Nội dung | Doc ghi | Tính ra | Ghi chú |
|---|---|---|---|---|
| ✅ | quantity min – max | 1 – 175 | 1 – 175 |  |
| ✅ | quantity_sold min – max | 1 – 40 | 1 – 40 |  |
| ✅ | gross_profit nhỏ nhất | -156,24 | -156,24 |  |
| ✅ | Số dòng gross_profit âm (mọi trạng thái) | 7.651 | 7.651 |  |
| ✅ | % dòng gross_profit âm (mọi trạng thái) | 6,38 | 6,38 |  |
| ✅ | shopping_hour → shopping_period: số giờ vi phạm | 0 | 0 |  |
| ✅ | transaction_date → is_holiday, holiday_name: số ngày vi phạm (cờ lễ gán ngẫu nhiên) | 730 | 730 |  |
| ✅ | % dòng is_holiday = Yes (khoảng) | 8 | 8 |  |
| ✅ | Số dòng 'Yes' mỗi ngày min – max | 3 – 24 | 3 – 24 |  |
| ✅ | discount_percent cố định theo sản phẩm (số SP vi phạm) | 0 | 0 |  |
| ✅ | overstock_status = Yes (số dòng) | 8 | 8 |  |
| ✅ | stockout_status chỉ có giá trị | No | No |  |
| ✅ | store_size_sqft chỉ có 1 giá trị | 1 | 1 |  |
| ✅ | customer_income chỉ có 1 giá trị | 1 | 1 |  |
| ✅ | country chỉ có 1 giá trị | 1 | 1 |  |
| ✅ | net_sales = gross_sales − discount_amount (dòng sai) | 0 | 0 |  |
| ✅ | total_amount = net_sales + tax_amount (dòng sai) | 0 | 0 |  |
| ✅ | cost_of_goods_sold = quantity_sold × unit_cost (dòng sai) | 0 | 0 |  |
| ✅ | quantity ≠ quantity_sold (dòng) | 1.200 | 1.200 |  |
| ✅ | gross_profit = net_sales − COGS (dòng sai) | 1.200 | 1.200 |  |
| ✅ | gross_profit = sales_revenue − COGS (dòng sai) | 0 | 0 |  |
| ✅ | Dòng lỗi trùng đúng 1.200 dòng quantity lỗi | True | True |  |
| ✅ | Tương quan CLV với chi tiêu thực của khách | -0,003 | -0,003 | nền theo khách, Completed |
| ✅ | Doanh thu tháng min – max | 373.153 – 415.388 | 373.153 – 415.388 |  |
| ✅ | Hệ số biến thiên doanh thu tháng % | 2,8 | 2,8 |  |
| ✅ | Doanh thu cửa hàng (2 năm) min – max | 38.644 – 54.084 | 38.644 – 54.084 |  |
| ✅ | Biên LN cửa hàng min – max % | 35,3 – 40,5 | 35,3 – 40,5 |  |
| ✅ | Biên LN ở mức chiết khấu 0% / 50% | 46,10 – -6,45 | 46,10 – -6,45 |  |
| ✅ | Biên LN danh mục thấp nhất | Kidswear | Kidswear |  |
| ✅ | Biên LN danh mục cao nhất | Supplements | Supplements |  |
| ✅ | Biên LN danh mục min – max % | 28,87 – 44,45 | 28,87 – 44,45 |  |
| ✅ | Số giao dịch mỗi khách min – max | 1 – 8 | 1 – 8 |  |
| ✅ | Số giao dịch TB mỗi khách | 1,55 | 1,55 |  |

### Mục 3.6

| | Nội dung | Doc ghi | Tính ra | Ghi chú |
|---|---|---|---|---|
| ✅ | Khách chỉ 1 giao dịch nhưng repeat_purchase = Yes | 26.143 | 26.143 | nền mọi dòng |
| ✅ | refund_amount > 0 khi không trả hàng (dòng) | 1.799 | 1.799 |  |
| ✅ | % dòng expired_product = Yes | 39,1 | 39,1 |  |
| ✅ | Doanh thu nếu KHÔNG sửa lỗi (mọi trạng thái) | 10.454.215,92 | 10.454.215,92 |  |
| ✅ | Doanh thu sau R05 (mọi trạng thái) | 9.995.644,58 | 9.995.644,58 |  |
| ✅ | Chênh lệch do 1.200 dòng lỗi % | 4,6 | 4,6 |  |
| ✅ | Doanh thu Completed | 9.482.650,06 | 9.482.650,06 |  |
| ✅ | Doanh thu thêm nếu tính cả Pending/Failed (khoảng) | 513.000 | 513.000 |  |

### Mục 3.7

| | Nội dung | Doc ghi | Tính ra | Ghi chú |
|---|---|---|---|---|
| ✅ | R01 – khóa rỗng (dòng) | 0 | 0 |  |
| ✅ | R02 – transaction_id trùng (dòng) | 0 | 0 |  |
| ✅ | R03 – ngày ngoài 2023 – 2024 (dòng) | 0 | 0 |  |
| ✅ | R04 – quantity_sold ≤ 0 (dòng) | 0 | 0 |  |
| ✅ | R05 – quantity ≠ quantity_sold (dòng) | 1.200 | 1.200 |  |
| ✅ | R06 – sau R05 còn lệch công thức (dòng) | 0 | 0 |  |
| ✅ | R07 – số dòng đổi chiết khấu sang 0 – 1 | 120.000 | 120.000 |  |
| ✅ | R08 – số danh mục con phải đổi tên | 4 | 4 |  |
| ✅ | R10 – customer_education thiếu (dòng) | 8.291 | 8.291 |  |
| ✅ | R10 – customer_occupation thiếu (dòng) | 3.649 | 3.649 |  |
| ✅ | R10 – customer_membership_status thiếu (dòng) | 12.088 | 12.088 |  |
| ✅ | R12 – số dòng is_completed = 1 | 113.931 | 113.931 |  |

### Mục 2.6 BR

| | Nội dung | Doc ghi | Tính ra | Ghi chú |
|---|---|---|---|---|
| ✅ | BR01 – % giao dịch chưa thanh toán thành công | 5,06 | 5,06 |  |
| ✅ | BR02 – total_amount = net_sales + tax ở % dòng | 100,0 | 100,0 |  |
| ✅ | BR05 – quantity bị phóng đại (lần) min – max | 3 – 7 | 3 – 7 |  |
| ✅ | BR08 – tỷ lệ lỗ ở mức 20% ≤ 10% và 25% > 10% | True | True |  |
| ✅ | BR09 – số giao dịch lỗ (Completed) | 7.276 | 7.276 |  |
| ✅ | BR09 – % giao dịch lỗ (Completed) | 6,39 | 6,39 |  |
| ✅ | BR10 – số sản phẩm lỗ (2 năm) | 318 | 318 |  |
| ✅ | BR12 – ngày cuối của dữ liệu | 2024-12-30 | 2024-12-30 |  |
| ✅ | BR14 – số cửa hàng – tháng | 4.800 | 4.800 |  |
| ✅ | BR14 – mức Đỏ (< 50%) | 146 | 146 |  |
| ✅ | BR14 – mức Vàng (< 70%) | 817 | 817 | nền < 70% (gồm cả Đỏ) |
| ✅ | BR16 – coupon_value > doanh thu (dòng) | 1.185 | 1.185 | nền mọi dòng, gốc |

### Mục 3.9

| | Nội dung | Doc ghi | Tính ra | Ghi chú |
|---|---|---|---|---|
| ✅ | S1 – Doanh thu | 9.482.650,06 | 9.482.650,06 |  |
| ✅ | S1 – Lợi nhuận gộp | 3.574.128,31 | 3.574.128,31 |  |
| ✅ | S1 – Biên lợi nhuận % | 37,69 | 37,69 |  |
| ✅ | S1 – Số đơn | 113.931 | 113.931 |  |
| ✅ | S1 – Doanh thu 2023 | 4.745.360 | 4.745.360 |  |
| ✅ | S1 – Doanh thu 2024 | 4.737.290 | 4.737.290 |  |
| ✅ | S2 – YoY 2024 % | -0,17 | -0,17 |  |
| ✅ | S2 – tháng thấp nhất / cao nhất (tháng) | 7 – 6 | 7 – 6 | nền YoY theo tháng 2024 |
| ✅ | S2 – mức thấp nhất / cao nhất % | -6,16 – 4,35 | -6,16 – 4,35 | nền YoY theo tháng 2024 |
| ✅ | S3 – East chiếm % doanh thu | 25,1 | 25,1 |  |
| ✅ | S4 – Food chiếm % doanh thu | 38,9 | 38,9 |  |
| ✅ | S4 – Beverages chiếm % doanh thu | 10,9 | 10,9 |  |
| ✅ | S4 – Household chiếm % doanh thu | 10,0 | 10,0 |  |
| ✅ | S5 – cuối tuần chiếm % số đơn | 28,6 | 28,6 |  |
| ✅ | S5 – số ngày lễ theo lịch Mỹ trong 2 năm | 18 | 18 |  |
| ✅ | S5 – AOV ngày lễ (theo lịch) / ngày thường | 83,15 – 83,23 | 83,15 – 83,23 |  |
| ✅ | S6 – AOV toàn chuỗi | 83,23 | 83,23 |  |
| ✅ | S6 – đơn vị mỗi đơn | 8,5 | 8,5 |  |
| ✅ | P1 – 20% sản phẩm top chiếm % doanh thu | 50,6 | 50,6 |  |
| ✅ | P2 – số sản phẩm xếp hạng được | 5.000 | 5.000 |  |
| ✅ | P3 – số sản phẩm lỗ | 318 | 318 |  |
| ✅ | P3 – doanh thu của SP lỗ | 320.942 | 320.942 |  |
| ✅ | P3 – số tiền lỗ | 56.553 | 56.553 | nền tổng gross_profit của SP lỗ |
| ✅ | P4 – ngành hàng biên thấp nhất / cao nhất | Baby Products / Stationery | Baby Products / Stationery |  |
| ✅ | P4 – biên ngành hàng min – max % | 34,93 – 40,11 | 34,93 – 40,11 |  |
| ✅ | P4 – biên Premium / Store Brand % | 36,50 – 38,26 | 36,50 – 38,26 |  |
| ✅ | P5 – biên ở mức 0/20/30/40/50 % | 46,10 – 30,30 – 24,10 – 8,29 – -6,45 | 46,10 – 30,30 – 24,10 – 8,29 – -6,45 |  |
| ✅ | P6 – chênh giá đối thủ cố định theo SP (số SP vi phạm) | 0 | 0 |  |
| ✅ | O1 – cửa hàng – tháng mức Đỏ / Vàng | 146 – 817 | 146 – 817 | nền Vàng = < 70% |
| ✅ | O2 – số giao dịch lỗ | 7.276 | 7.276 |  |
| ✅ | O2 – tổng tiền lỗ | 56.553 | 56.553 |  |
| ✅ | O2 – giao dịch lỗ khi chiết khấu < 20% | 0 | 0 |  |
| ✅ | O2 – tỷ lệ lỗ ở mức 50% | 57,8 | 57,8 |  |
| ✅ | O3 – SP chiết khấu ≥ 30% chiếm % doanh thu | 11,02 | 11,02 |  |
| ✅ | O3 – lợi nhuận từ SP chiết khấu ≥ 30% | 112.647 | 112.647 |  |
| ✅ | O4 – tỷ lệ trả hàng % | 3,06 | 3,06 | nền Completed |
| ✅ | O4 – tỷ lệ khiếu nại % | 2,97 | 2,97 | nền Completed |
| ✅ | O4 – thời gian chờ TB (phút) | 5,23 | 5,23 | nền Completed |
| ✅ | O4 – thời gian chờ theo cửa hàng min – max | 4,85 – 5,61 | 4,85 – 5,61 | nền Completed |
| ✅ | O5 – % Failed + Pending | 5,06 | 5,06 |  |
| ✅ | O5 – % Failed | 2,03 | 2,03 |  |
| ✅ | O6 – overstock Yes (dòng) | 8 | 8 |  |
| ✅ | O6 – % cặp cửa hàng – SP chỉ có 1 dòng | 94,2 | 94,2 |  |
| ✅ | O6 – % dòng ghi hết hạn | 39,1 | 39,1 |  |
| ✅ | O7 – số cửa hàng – tháng | 4.800 | 4.800 |  |
| ✅ | C1 – số khách có giao dịch Completed | 73.561 | 73.561 |  |
| ✅ | C1 – AOV theo phân khúc min – max | 82,27 – 83,90 | 82,27 – 83,90 |  |
| ✅ | C1 – AOV theo nhóm tuổi min – max | 82,36 – 83,92 | 82,36 – 83,92 |  |
| ✅ | C2 – số khách mua ≥ 2 lần | 29.547 | 29.547 |  |
| ✅ | C2 – % khách mua ≥ 2 lần | 40,2 | 40,2 |  |
| ✅ | C2 – số đơn TB mỗi khách | 1,55 | 1,55 |  |
| ✅ | C2 – trung vị khoảng cách 2 lần mua (ngày) | 192 | 192 | nền TB mỗi khách |
| ✅ | C3 – khách mua cả 2023 và 2024 | 17.192 | 17.192 |  |
| ✅ | C3 – % giao dịch 2024 của khách đã mua 2023 | 37,8 | 37,8 |  |
| ✅ | C4 – 10% khách chi tiêu cao nhất chiếm % doanh thu | 35,0 | 35,0 | nền top floor(10%) |
| ✅ | C4 – Recency trung vị (ngày) | 283 | 283 |  |
| ✅ | C4 – Monetary trung vị (USD) | 85,0 | 85,0 |  |
| ✅ | C5 – buổi sáng chiếm % số đơn | 58,1 | 58,1 |  |
| ✅ | C5 – Late Night chiếm % số đơn | 1,5 | 1,5 |  |
| ✅ | C6 – In Store / Mobile App / Website % | 59,7 – 15,1 – 10,2 | 59,7 – 15,1 – 10,2 | nền số đơn |
| ✅ | C6 – Credit Card / Cash % | 30,2 – 19,8 | 30,2 – 19,8 |  |
| ✅ | C7 – Weekly Stock-Up / Routine Grocery / Quick Purchase % | 25,2 – 24,9 – 15,0 | 25,2 – 24,9 – 15,0 |  |
| ✅ | C7 – mục đích có AOV cao nhất | Promotional Shopping | Promotional Shopping |  |
| ✅ | C7 – AOV cao nhất | 84,61 | 84,61 |  |
| ✅ | C8 – % giao dịch có khuyến mãi | 35,2 | 35,2 |  |
| ✅ | C8 – % giao dịch dùng coupon | 14,0 | 14,0 |  |
| ✅ | C8 – AOV có / không khuyến mãi | 83,42 – 83,13 | 83,42 – 83,13 |  |
| ✅ | C8 – biên LN có / không khuyến mãi % | 37,61 – 37,73 | 37,61 – 37,73 |  |
| ✅ | C9 – hội viên chiếm % số đơn | 70,0 | 70,0 |  |
| ✅ | C9 – AOV hội viên / không hội viên | 83,2 – 83,2 | 83,2 – 83,2 |  |
| ✅ | C10 – % khách mua lặp lại mua ≥ 2 ngành hàng | 83,5 | 83,5 |  |
| ✅ | C11 – số kênh marketing / mức phản hồi | 8 – 4 | 8 – 4 |  |

### Mục 2.7 / 2.8

| | Nội dung | Doc ghi | Tính ra | Ghi chú |
|---|---|---|---|---|
| ✅ | AI-1 – số dòng đầu vào (cửa hàng × tháng) | 4.800 | 4.800 |  |
| ✅ | AI-2 – số khách đầu vào | 73.561 | 73.561 |  |
| ✅ | AOV theo thuộc tính khách min – max | 81,73 – 83,92 | 81,73 – 83,92 |  |
| ✅ | Biên LN theo thuộc tính khách min – max % | 37,1 – 38,1 | 37,1 – 38,1 |  |

### Mục 5.5

| | Nội dung | Doc ghi | Tính ra | Ghi chú |
|---|---|---|---|---|
| ✅ | DIM_DATE – số ngày 01/01/2023 – 31/12/2024 | 731 | 731 |  |
| ✅ | DIM_DATE – week_number là tuần ISO (% ngày khớp) | 100,0 | 100,0 |  |
| ✅ | DIM_DATE – tuần của 01/01/2023 / 30/12/2024 | 52 – 1 | 52 – 1 |  |
| ✅ | DIM_CUSTOMER – customer_education: số khách trống ở một số dòng | 1.497 | 1.497 |  |
| ✅ | DIM_CUSTOMER – customer_education: số khách trống ở mọi dòng → Unknown | 4.539 | 4.539 |  |
| ✅ | DIM_CUSTOMER – customer_occupation: số khách trống ở một số dòng | 2.251 | 2.251 |  |
| ✅ | DIM_CUSTOMER – customer_occupation: số khách trống ở mọi dòng → Unknown | 1.341 | 1.341 |  |
| ✅ | price_gap_band ±1: Rẻ hơn / Tương đương / Đắt hơn (số SP) | 654 – 3.675 – 671 | 654 – 3.675 – 671 |  |
| ✅ | Ngưỡng ±5 cũ: số SP rơi vào 'Tương đương' | 4.956 | 4.956 |  |
| ✅ | Khoảng chênh giá phân vị 10% – 90% | -1,27 – 1,27 | -1,27 – 1,27 |  |
| ✅ | DIM_TIME – số giờ | 24 | 24 |  |
| ✅ | DIM_CHANNEL – số dòng | 5 | 5 |  |
| ✅ | DIM_PAYMENT – số tổ hợp (≤ 18) | 18 | 18 |  |
| ✅ | DIM_PROMOTION – số tổ hợp ≤ 16 (thực tế 15) | True | True |  |
| ✅ | DIM_MARKETING – số tổ hợp (≤ 32) | 32 | 32 |  |
| ✅ | DIM_SHOPPING_MISSION – số dòng | 7 | 7 |  |

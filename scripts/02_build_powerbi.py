# -*- coding: utf-8 -*-
"""
Sinh project Power BI (định dạng PBIP: semantic model TMDL + báo cáo PBIR) cho Supermarket_DDS.

    python scripts/02_build_powerbi.py

Kết quả: thư mục powerbi/ (mở powerbi/Supermarket.pbip bằng Power BI Desktop).
CẢNH BÁO: chạy lại script sẽ GHI ĐÈ mọi chỉnh sửa đã lưu trong powerbi/ từ Power BI Desktop.

Thiết kế bám theo Data Modeling Doc:
  - KPI K01 – K32 (mục 2.5), quy tắc BR01 (chỉ tính Completed), BR06 (tỷ lệ = tổng tử / tổng mẫu),
    BR11, BR12, BR14, BR19 (mục 2.6); phân cấp chiều (mục 5.6).
  - 3 dashboard + 1 trang khách hàng (mục 2.2, 2.3, 4.1): Dashboard 1 (S1 – S6), Dashboard 2 (P1 – P6),
    Dashboard 3 (O1 – O5, bảng cảnh báo BR14), Phân tích khách hàng (C1 – C11).
"""
import json
import shutil
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "powerbi"
NAME = "Supermarket"
SM = OUT / f"{NAME}.SemanticModel"
RP = OUT / f"{NAME}.Report"
PBI_THEMES = Path(r"C:\Program Files\Microsoft Power BI Desktop\bin\WebView2Resources\minerva\sharedresources\BaseThemes")
THEME = "CY25SU12"
SCHEMA = "https://developer.microsoft.com/json-schemas/fabric/item/report/definition"

FMT_USD = r'\$#,0'
FMT_USD2 = r'\$#,0.00'
FMT_PCT = '0.00%'
FMT_INT = '#,0'
FMT_DEC = '#,0.00'


def guid(*parts):
    return str(uuid.uuid5(uuid.NAMESPACE_URL, "supermarket-pbip/" + "/".join(parts)))


def q(name):
    """Tên đối tượng TMDL: đặt trong nháy đơn khi có ký tự đặc biệt."""
    if name.replace("_", "").isalnum() and not name[0].isdigit():
        return name
    return "'" + name.replace("'", "''") + "'"


# ---------------------------------------------------------------------------------------------------------------------
# 1. SEMANTIC MODEL
# ---------------------------------------------------------------------------------------------------------------------
# Cột: (tên trong model, cột nguồn, kiểu, tuỳ chọn)
#   tuỳ chọn: hidden, fmt, sort (tên cột sắp xếp), key (cột khóa của bảng ngày), cat (dataCategory)
def col(name, src, dtype, **o):
    return dict(name=name, src=src, dtype=dtype, **o)


def m_table(item, steps=None, remove=("etl_run_id", "updated_run_id", "load_date")):
    """Biểu thức Power Query: đọc bảng DDS, bỏ cột kiểm toán, thêm các bước tuỳ chọn."""
    lines = [
        "let",
        "    Source = Sql.Database(SqlServer, Database),",
        f'    T = Source{{[Schema="dbo",Item="{item}"]}}[Data],',
        f'    Base = Table.RemoveColumns(T, {{{", ".join(json.dumps(c) for c in remove)}}}, MissingField.Ignore)',
    ]
    last = "Base"
    for name, expr in (steps or []):
        lines[-1] += ","
        lines.append(f"    {name} = {expr.replace('{prev}', last)}")
        last = name
    lines += ["in", f"    {last}"]
    return lines


TABLES = []

TABLES.append(dict(
    name="FACT_SALES",
    desc="DF13 – 1 dòng = 1 giao dịch (BR04). Mọi trạng thái thanh toán; measure tự lọc Completed (BR01).",
    m=m_table("FACT_SALES", [
        # Lấy customer_id để đếm khách phân biệt qua mọi phiên bản SCD2 (K23 – K28)
        ("C", 'Table.SelectColumns(Source{[Schema="dbo",Item="DIM_CUSTOMER"]}[Data], {"customer_key", "customer_id"})'),
        ("J", 'Table.NestedJoin(Base, {"customer_key"}, C, {"customer_key"}, "cus", JoinKind.LeftOuter)'),
        ("X", 'Table.ExpandTableColumn(J, "cus", {"customer_id"})'),
    ], remove=("etl_run_id", "load_date")),
    cols=[
        col("sales_key", "sales_key", "int64", hidden=1),
        col("date_key", "date_key", "int64", hidden=1),
        col("time_key", "time_key", "int64", hidden=1),
        col("customer_key", "customer_key", "int64", hidden=1),
        col("store_key", "store_key", "int64", hidden=1),
        col("product_key", "product_key", "int64", hidden=1),
        col("channel_key", "channel_key", "int64", hidden=1),
        col("payment_key", "payment_key", "int64", hidden=1),
        col("promotion_key", "promotion_key", "int64", hidden=1),
        col("marketing_key", "marketing_key", "int64", hidden=1),
        col("mission_key", "mission_key", "int64", hidden=1),
        col("Transaction ID", "transaction_id", "string"),
        col("customer_id", "customer_id", "string", hidden=1),
        col("quantity_sold", "quantity_sold", "int64", hidden=1),
        col("gross_sales", "gross_sales", "decimal", hidden=1),
        col("discount_amount", "discount_amount", "decimal", hidden=1),
        col("net_sales", "net_sales", "decimal", hidden=1),
        col("tax_amount", "tax_amount", "decimal", hidden=1),
        col("cost_of_goods_sold", "cost_of_goods_sold", "decimal", hidden=1),
        col("gross_profit", "gross_profit", "decimal", hidden=1),
        col("return_quantity", "return_quantity", "int64", hidden=1),
        col("checkout_wait_minutes", "checkout_wait_minutes", "decimal", hidden=1),
        col("is_completed", "is_completed", "int64", hidden=1),
        col("is_loss_making", "is_loss_making", "int64", hidden=1),
        col("return_flag", "return_flag", "int64", hidden=1),
        col("complaint_flag", "complaint_flag", "int64", hidden=1),
        col("Complaint Category", "complaint_category", "string"),
    ],
))

TABLES.append(dict(
    name="DIM_DATE",
    desc="DF03 – 731 ngày 2023 – 2024, ngày lễ theo lịch Mỹ. Bảng ngày của model (bỏ dòng Unknown -1).",
    data_category="Time",
    m=m_table("DIM_DATE", [
        ("K", 'Table.SelectRows({prev}, each [date_key] <> -1)'),
        ("D1", 'Table.AddColumn({prev}, "day_type", each if [is_weekend] = 1 then "Cuối tuần" else "Ngày thường", type text)'),
        ("D2", 'Table.AddColumn({prev}, "holiday_type", each if [is_holiday] = 1 then "Ngày lễ" else "Ngày thường", type text)'),
        ("D3", 'Table.AddColumn({prev}, "season_order", each if [season] = "Spring" then 1 else if [season] = "Summer" then 2 '
               'else if [season] = "Autumn" then 3 else 4, Int64.Type)'),
    ], remove=("etl_run_id", "load_date", "prev_year_date_key")),
    cols=[
        col("date_key", "date_key", "int64", hidden=1),
        col("Date", "full_date", "dateTime", fmt="dd/mm/yyyy", key=1),
        col("Day of Month", "day_of_month", "int64"),
        col("day_of_week", "day_of_week", "int64", hidden=1),
        col("Day Name", "day_name", "string", sort="day_of_week"),
        col("ISO Week", "week_number", "int64"),
        col("ISO Year", "iso_year", "int64"),
        col("month_number", "month", "int64", hidden=1),
        col("Month", "month_name", "string", sort="month"),
        col("Year Month", "year_month", "string"),
        col("Quarter", "quarter", "int64", fmt='"Q"0'),
        col("Year", "year", "int64"),
        col("is_weekend", "is_weekend", "int64", hidden=1),
        col("is_holiday", "is_holiday", "int64", hidden=1),
        col("Holiday Name", "holiday_name", "string"),
        col("Season", "season", "string", sort="season_order"),
        col("season_order", "season_order", "int64", hidden=1),
        col("Day Type", "day_type", "string"),
        col("Holiday Type", "holiday_type", "string"),
    ],
    hier=[
        ("Calendar", [("Year", "Year"), ("Quarter", "Quarter"), ("Month", "Month"), ("Date", "Date")]),
        ("ISO Calendar", [("ISO Year", "ISO Year"), ("ISO Week", "ISO Week"), ("Date", "Date")]),
    ],
))

TABLES.append(dict(
    name="DIM_TIME",
    desc="DF04 – 24 giờ trong ngày, buổi suy ra từ giờ.",
    m=m_table("DIM_TIME", [
        ("P", 'Table.AddColumn({prev}, "period_order", each if [shopping_period] = "Early Morning" then 1 '
              'else if [shopping_period] = "Morning" then 2 else if [shopping_period] = "Afternoon" then 3 '
              'else if [shopping_period] = "Evening" then 4 else if [shopping_period] = "Late Night" then 5 else 9, Int64.Type)'),
    ]),
    cols=[
        col("time_key", "time_key", "int64", hidden=1),
        col("Hour", "shopping_hour", "int64", fmt="00"),
        col("Shopping Period", "shopping_period", "string", sort="period_order"),
        col("period_order", "period_order", "int64", hidden=1),
    ],
    hier=[("Period - Hour", [("Shopping Period", "Shopping Period"), ("Hour", "Hour")])],
))

TABLES.append(dict(
    name="DIM_CUSTOMER",
    desc="DF05 – SCD2 (phân khúc, hội viên) + SCD1. Đếm khách dùng FACT_SALES[customer_id], không đếm khóa.",
    m=m_table("DIM_CUSTOMER"),
    cols=[
        col("customer_key", "customer_key", "int64", hidden=1),
        col("Customer ID", "customer_id", "string"),
        col("Effective Date", "effective_date", "dateTime", fmt="dd/mm/yyyy"),
        col("Expiry Date", "expiry_date", "dateTime", fmt="dd/mm/yyyy"),
        col("Is Current", "is_current", "int64"),
        col("Customer Age", "customer_age", "int64"),
        col("Age Group", "age_group", "string"),
        col("Gender", "customer_gender", "string"),
        col("Marital Status", "customer_marital_status", "string"),
        col("Education", "customer_education", "string"),
        col("Occupation", "customer_occupation", "string"),
        col("Household Size", "household_size", "int64"),
        col("Number of Children", "number_of_children", "int64"),
        col("Customer Area Type", "customer_area_type", "string"),
        col("Customer Region", "customer_region", "string"),
        col("Customer Since Year", "customer_since_year", "int64"),
        col("Customer Segment", "customer_segment", "string"),
        col("Membership Tier", "membership_tier", "string"),
        col("Membership Status", "customer_membership_status", "string"),
        col("loyalty_program_member", "loyalty_program_member", "int64", hidden=1),
    ],
))
# Nhãn hội viên (C9)
TABLES[-1]["m"] = m_table("DIM_CUSTOMER", [
    ("L", 'Table.AddColumn({prev}, "member_label", each if [loyalty_program_member] = 1 then "Hội viên" '
          'else if [loyalty_program_member] = 0 then "Không là hội viên" else "Unknown", type text)'),
])
TABLES[-1]["cols"].append(col("Loyalty Member", "member_label", "string"))

TABLES.append(dict(
    name="DIM_STORE",
    desc="DF06 – SCD1, 200 cửa hàng + Unknown.",
    m=m_table("DIM_STORE"),
    cols=[
        col("store_key", "store_key", "int64", hidden=1),
        col("Store ID", "store_id", "string"),
        col("Store Region", "store_region", "string"),
        col("Store City", "store_city", "string"),
        col("Store Area Type", "store_area_type", "string"),
        col("Store Type", "store_type", "string"),
        col("Store Age (years)", "store_age_years", "int64"),
        col("Checkout Counters", "number_of_checkout_counters", "int64"),
        col("Self Checkout Counters", "number_of_self_checkout_counters", "int64"),
        col("Operational Status", "store_operational_status", "string"),
    ],
    hier=[("Region - Store", [("Store Region", "Store Region"), ("Store ID", "Store ID")])],
))

TABLES.append(dict(
    name="DIM_PRODUCT",
    desc="DF07 – SCD2 (giá vốn, giá, chiết khấu, trạng thái) + SCD1 (mô tả, phân cấp).",
    m=m_table("DIM_PRODUCT", [
        ("B", 'Table.AddColumn({prev}, "discount_band_order", each if [discount_band] = "0%" then 1 '
              'else if [discount_band] = "5-10%" then 2 else if [discount_band] = "15-20%" then 3 '
              'else if [discount_band] = "25-30%" then 4 else if [discount_band] = "40-50%" then 5 else 9, Int64.Type)'),
        ("G", 'Table.AddColumn({prev}, "price_gap_order", each if [price_gap_band] = "Rẻ hơn đối thủ" then 1 '
              'else if [price_gap_band] = "Tương đương" then 2 else if [price_gap_band] = "Đắt hơn đối thủ" then 3 else 9, Int64.Type)'),
    ]),
    cols=[
        col("product_key", "product_key", "int64", hidden=1),
        col("Product ID", "product_id", "string"),
        col("Effective Date", "effective_date", "dateTime", fmt="dd/mm/yyyy"),
        col("Expiry Date", "expiry_date", "dateTime", fmt="dd/mm/yyyy"),
        col("Is Current", "is_current", "int64"),
        col("Product Name", "product_name", "string"),
        col("Brand", "brand", "string"),
        col("Brand Type", "brand_type", "string"),
        col("Product Type", "product_type", "string"),
        col("Product Segment", "product_segment", "string"),
        col("Country of Origin", "country_of_origin", "string"),
        col("Department", "product_department", "string"),
        col("Category", "product_category", "string"),
        col("Subcategory", "product_subcategory", "string"),
        col("Unit Cost", "unit_cost", "decimal", fmt=FMT_USD2),
        col("Regular Price", "regular_price", "decimal", fmt=FMT_USD2),
        col("Discount %", "discount_percent", "decimal", fmt="0"),
        col("Product Status", "product_status", "string"),
        col("Discount Band", "discount_band", "string", sort="discount_band_order"),
        col("discount_band_order", "discount_band_order", "int64", hidden=1),
        col("is_high_discount", "is_high_discount", "int64", hidden=1),
        col("Price Gap vs Competitor", "price_gap_vs_competitor", "decimal", fmt=FMT_DEC),
        col("Price Gap Band", "price_gap_band", "string", sort="price_gap_order"),
        col("price_gap_order", "price_gap_order", "int64", hidden=1),
    ],
    hier=[
        ("Product Hierarchy", [("Department", "Department"), ("Category", "Category"),
                               ("Subcategory", "Subcategory"), ("Product", "Product Name")]),
        ("Discount", [("Discount Band", "Discount Band"), ("Discount %", "Discount %")]),
    ],
))

TABLES.append(dict(
    name="DIM_CHANNEL",
    desc="DF08 – kênh bán; Online = Mobile App, Website, Home Delivery (BR15).",
    m=m_table("DIM_CHANNEL"),
    cols=[
        col("channel_key", "channel_key", "int64", hidden=1),
        col("Sales Channel", "sales_channel", "string"),
        col("is_online", "is_online", "int64", hidden=1),
        col("Channel Group", "channel_group", "string"),
    ],
    hier=[("Channel", [("Channel Group", "Channel Group"), ("Sales Channel", "Sales Channel")])],
))

TABLES.append(dict(
    name="DIM_PAYMENT",
    desc="DF09 – phương thức × trạng thái thanh toán.",
    m=m_table("DIM_PAYMENT"),
    cols=[
        col("payment_key", "payment_key", "int64", hidden=1),
        col("Payment Method", "payment_method", "string"),
        col("Payment Status", "payment_status", "string"),
        col("is_completed", "is_completed", "int64", hidden=1),
    ],
))

TABLES.append(dict(
    name="DIM_PROMOTION",
    desc="DF10 – loại khuyến mãi × dùng coupon (BR16).",
    m=m_table("DIM_PROMOTION", [
        ("C", 'Table.AddColumn({prev}, "coupon_label", each if [coupon_used] = 1 then "Dùng coupon" else "Không dùng coupon", type text)'),
    ]),
    cols=[
        col("promotion_key", "promotion_key", "int64", hidden=1),
        col("promotion_active", "promotion_active", "int64", hidden=1),
        col("Promotion Type", "promotion_type", "string"),
        col("coupon_used", "coupon_used", "int64", hidden=1),
        col("Coupon", "coupon_label", "string"),
    ],
))

TABLES.append(dict(
    name="DIM_MARKETING",
    desc="DF11 – kênh marketing × phản hồi chiến dịch.",
    m=m_table("DIM_MARKETING"),
    cols=[
        col("marketing_key", "marketing_key", "int64", hidden=1),
        col("Marketing Channel", "marketing_channel", "string"),
        col("Campaign Response", "campaign_response", "string"),
    ],
))

TABLES.append(dict(
    name="DIM_SHOPPING_MISSION",
    desc="DF12 – mục đích mua sắm.",
    m=m_table("DIM_SHOPPING_MISSION"),
    cols=[
        col("mission_key", "mission_key", "int64", hidden=1),
        col("Shopping Mission", "shopping_mission", "string"),
    ],
))

RELATIONSHIPS = [
    ("date_key", "DIM_DATE", "date_key"),
    ("time_key", "DIM_TIME", "time_key"),
    ("customer_key", "DIM_CUSTOMER", "customer_key"),
    ("store_key", "DIM_STORE", "store_key"),
    ("product_key", "DIM_PRODUCT", "product_key"),
    ("channel_key", "DIM_CHANNEL", "channel_key"),
    ("payment_key", "DIM_PAYMENT", "payment_key"),
    ("promotion_key", "DIM_PROMOTION", "promotion_key"),
    ("marketing_key", "DIM_MARKETING", "marketing_key"),
    ("mission_key", "DIM_SHOPPING_MISSION", "mission_key"),
]

F = "FACT_SALES"
DONE = f"{F}[is_completed] = 1"

# (tên, DAX, định dạng, thư mục, mô tả)
MEASURES = [
    # ---- 1. Sales Performance (K01 – K08)
    ("Net Sales", f"CALCULATE ( SUM ( {F}[net_sales] ), {DONE} )", FMT_USD, "1. Sales",
     "K01 – Doanh thu = SUM(net_sales), chỉ giao dịch Completed (BR01, BR02)."),
    ("Gross Profit", f"CALCULATE ( SUM ( {F}[gross_profit] ), {DONE} )", FMT_USD, "1. Sales",
     "K02 – Lợi nhuận gộp = net_sales − COGS (BR03)."),
    ("Profit Margin %", "DIVIDE ( [Gross Profit], [Net Sales] )", FMT_PCT, "1. Sales", "K03 – K02 / K01."),
    ("Orders", f"CALCULATE ( COUNTROWS ( {F} ), {DONE} )", FMT_INT, "1. Sales",
     "K04 – Số đơn; 1 dòng Fact = 1 transaction_id (BR04)."),
    ("AOV", "DIVIDE ( [Net Sales], [Orders] )", FMT_USD2, "1. Sales", "K05 – Giá trị đơn trung bình = K01 / K04."),
    ("Units Sold", f"CALCULATE ( SUM ( {F}[quantity_sold] ), {DONE} )", FMT_INT, "1. Sales",
     "K06 – Số đơn vị bán (đã sửa theo R05, BR05)."),
    ("Units per Order", "DIVIDE ( [Units Sold], [Orders] )", "#,0.0", "1. Sales", "S6 – Số đơn vị mỗi đơn."),
    ("Net Sales PM",
     "IF ( HASONEVALUE ( DIM_DATE[Year Month] ), CALCULATE ( [Net Sales], DATEADD ( DIM_DATE[Date], -1, MONTH ) ) )",
     FMT_USD, "1. Sales", "Doanh thu tháng trước; chỉ tính khi đang xem đúng một tháng."),
    ("Sales MoM %", "VAR pm = [Net Sales PM]\nRETURN IF ( NOT ISBLANK ( pm ), DIVIDE ( [Net Sales] - pm, pm ) )",
     FMT_PCT, "1. Sales", "K07 – Tăng trưởng so với tháng trước."),
    ("Net Sales PY",
     "IF ( HASONEVALUE ( DIM_DATE[Year] ), CALCULATE ( [Net Sales], SAMEPERIODLASTYEAR ( DIM_DATE[Date] ) ) )",
     FMT_USD, "1. Sales", "Doanh thu cùng kỳ năm trước; chỉ tính khi đang xem đúng một năm (chỉ có cho 2024)."),
    ("Sales YoY %", "VAR py = [Net Sales PY]\nRETURN IF ( NOT ISBLANK ( py ), DIVIDE ( [Net Sales] - py, py ) )",
     FMT_PCT, "1. Sales", "K07 – Tăng trưởng so với cùng kỳ năm trước."),
    ("Sales Contribution %", "DIVIDE ( [Net Sales], CALCULATE ( [Net Sales], ALLSELECTED () ) )", FMT_PCT, "1. Sales",
     "K08 – Tỷ trọng doanh thu của nhóm trong phạm vi đang chọn."),

    # ---- 2. Product & Pricing (K09 – K14)
    ("Avg Discount %",
     f"DIVIDE (\n    CALCULATE ( SUM ( {F}[discount_amount] ), {DONE} ),\n    CALCULATE ( SUM ( {F}[gross_sales] ), {DONE} )\n)",
     FMT_PCT, "2. Product & Pricing", "K09 – SUM(discount_amount) / SUM(gross_sales)."),
    ("Loss-making Products",
     "COUNTROWS ( FILTER ( VALUES ( DIM_PRODUCT[Product ID] ), [Gross Profit] < 0 ) )",
     FMT_INT, "2. Product & Pricing", "K11 – Số sản phẩm có tổng lợi nhuận gộp âm trong kỳ (BR10)."),
    ("Loss-making Products Profit",
     "SUMX ( FILTER ( VALUES ( DIM_PRODUCT[Product ID] ), [Gross Profit] < 0 ), [Gross Profit] )",
     FMT_USD, "2. Product & Pricing", "P3 – Tổng lợi nhuận gộp (âm) của các sản phẩm lỗ."),
    ("Loss Product Sales", "IF ( HASONEVALUE ( DIM_PRODUCT[Product ID] ) && [Gross Profit] < 0, [Net Sales] )",
     FMT_USD, "2. Product & Pricing", "P3 – Doanh thu của sản phẩm kém hiệu quả (trống nếu sản phẩm có lãi)."),
    ("Loss Product Profit", "IF ( HASONEVALUE ( DIM_PRODUCT[Product ID] ) && [Gross Profit] < 0, [Gross Profit] )",
     FMT_USD, "2. Product & Pricing", "P3 – Lợi nhuận gộp (âm) của sản phẩm kém hiệu quả."),
    ("Pareto Top 20% Share %",
     "VAR p =\n    FILTER (\n        ADDCOLUMNS ( VALUES ( DIM_PRODUCT[Product ID] ), \"@s\", [Net Sales] ),\n"
     "        NOT ISBLANK ( [@s] )\n    )\nVAR n = INT ( COUNTROWS ( p ) * 0.2 )\n"
     "RETURN DIVIDE ( SUMX ( TOPN ( n, p, [@s], DESC ), [@s] ), [Net Sales] )",
     FMT_PCT, "2. Product & Pricing", "K13 – Doanh thu của 20% sản phẩm bán tốt nhất / tổng doanh thu."),
    ("Avg Selling Price", "DIVIDE ( [Net Sales], [Units Sold] )", FMT_USD2, "2. Product & Pricing",
     "K14 – K01 / K06."),
    ("High Discount Sales Share %",
     "DIVIDE ( CALCULATE ( [Net Sales], DIM_PRODUCT[is_high_discount] = 1 ), [Net Sales] )",
     FMT_PCT, "2. Product & Pricing", "K17 – Doanh thu sản phẩm chiết khấu ≥ 30% / K01 (BR08)."),
    ("High Discount Gross Profit", "CALCULATE ( [Gross Profit], DIM_PRODUCT[is_high_discount] = 1 )",
     FMT_USD, "2. Product & Pricing", "O3 – Lợi nhuận gộp từ sản phẩm chiết khấu ≥ 30%."),
    ("Product Rank by Sales",
     "IF (\n    HASONEVALUE ( DIM_PRODUCT[Product Name] ) && NOT ISBLANK ( [Net Sales] ),\n"
     "    RANKX ( ALLSELECTED ( DIM_PRODUCT[Product Name] ), [Net Sales], , DESC )\n)",
     FMT_INT, "2. Product & Pricing", "K12 – Hạng sản phẩm theo doanh thu trong phạm vi đang chọn."),

    # ---- 3. Operational Risk (K15 – K22)
    ("Loss Orders", f"CALCULATE ( [Orders], {F}[is_loss_making] = 1 )", FMT_INT, "3. Operations",
     "K15 – Số giao dịch lỗ (gross_profit < 0, BR09)."),
    ("Loss Rate %", "DIVIDE ( [Loss Orders] + 0, [Orders] )", FMT_PCT, "3. Operations", "K16 – K15 / K04."),
    ("Loss Amount", f"CALCULATE ( [Gross Profit], {F}[is_loss_making] = 1 )", FMT_USD, "3. Operations",
     "O2 – Tổng lợi nhuận gộp (âm) của giao dịch lỗ."),
    ("Return Rate %", f"DIVIDE ( CALCULATE ( [Orders], {F}[return_flag] = 1 ) + 0, [Orders] )", FMT_PCT, "3. Operations",
     "K19 – Giao dịch có trả hàng / K04 (BR17)."),
    ("Complaint Rate %", f"DIVIDE ( CALCULATE ( [Orders], {F}[complaint_flag] = 1 ) + 0, [Orders] )", FMT_PCT,
     "3. Operations", "K20 – Giao dịch có khiếu nại / K04 (BR17)."),
    ("Avg Checkout Wait (min)", f"CALCULATE ( AVERAGE ( {F}[checkout_wait_minutes] ), {DONE} )", FMT_DEC,
     "3. Operations", "K21 – Thời gian chờ thanh toán trung bình (phút)."),
    ("All Transactions", f"COUNTROWS ( {F} )", FMT_INT, "3. Operations",
     "Số giao dịch mọi trạng thái thanh toán (mẫu số của K22)."),
    ("Payment Failure Rate %", f"DIVIDE ( CALCULATE ( COUNTROWS ( {F} ), {F}[is_completed] = 0 ) + 0, [All Transactions] )",
     FMT_PCT, "3. Operations", "K22 – Giao dịch Failed hoặc Pending / mọi giao dịch."),
    ("Store Avg Monthly Sales",
     "IF (\n    HASONEVALUE ( DIM_STORE[Store ID] ),\n"
     "    CALCULATE ( AVERAGEX ( VALUES ( DIM_DATE[Year Month] ), [Net Sales] ), REMOVEFILTERS ( DIM_DATE ) )\n)",
     FMT_USD, "3. Operations", "BR14 – Doanh thu tháng trung bình của chính cửa hàng (toàn bộ 24 tháng)."),
    ("Sales vs Store Avg %",
     "IF (\n    HASONEVALUE ( DIM_STORE[Store ID] ) && HASONEVALUE ( DIM_DATE[Year Month] ),\n"
     "    DIVIDE ( [Net Sales], [Store Avg Monthly Sales] )\n)",
     FMT_PCT, "3. Operations", "BR14 – Doanh thu cửa hàng – tháng / doanh thu tháng trung bình của cửa hàng."),
    ("Alert Level",
     "VAR r = [Sales vs Store Avg %]\nRETURN\n    SWITCH ( TRUE (), ISBLANK ( r ), BLANK (), r < 0.5, \"Đỏ\", r < 0.7, \"Vàng\" )",
     None, "3. Operations", "K18 / BR14 – Đỏ: < 50%; Vàng: < 70% doanh thu tháng trung bình của cửa hàng."),
    ("Alert Net Sales", "IF ( NOT ISBLANK ( [Alert Level] ), [Net Sales] )", FMT_USD, "3. Operations",
     "Doanh thu của cửa hàng – tháng bị cảnh báo (trống nếu bình thường)."),
    ("Alert Store Avg", "IF ( NOT ISBLANK ( [Alert Level] ), [Store Avg Monthly Sales] )", FMT_USD, "3. Operations",
     "Doanh thu tháng trung bình của cửa hàng bị cảnh báo."),
    ("Alert Ratio %", "IF ( NOT ISBLANK ( [Alert Level] ), [Sales vs Store Avg %] )", FMT_PCT, "3. Operations",
     "Tỷ lệ so với mức bình thường của cửa hàng – tháng bị cảnh báo."),
    ("Red Alerts",
     "COUNTROWS (\n    FILTER (\n        CROSSJOIN ( VALUES ( DIM_STORE[Store ID] ), VALUES ( DIM_DATE[Year Month] ) ),\n"
     "        [Sales vs Store Avg %] < 0.5 && NOT ISBLANK ( [Sales vs Store Avg %] )\n    )\n) + 0",
     FMT_INT, "3. Operations", "K18 – Số cửa hàng – tháng mức Đỏ (< 50%)."),
    ("Yellow Alerts",
     "COUNTROWS (\n    FILTER (\n        CROSSJOIN ( VALUES ( DIM_STORE[Store ID] ), VALUES ( DIM_DATE[Year Month] ) ),\n"
     "        [Sales vs Store Avg %] < 0.7 && NOT ISBLANK ( [Sales vs Store Avg %] )\n    )\n) + 0",
     FMT_INT, "3. Operations", "K18 – Số cửa hàng – tháng mức Vàng (< 70%, gồm cả mức Đỏ)."),

    # ---- 4. Customer (K23 – K32)
    ("Active Customers", f"CALCULATE ( DISTINCTCOUNT ( {F}[customer_id] ), {DONE} )", FMT_INT, "4. Customer",
     "K23 – Số khách có giao dịch Completed trong kỳ (đếm customer_id, không đếm phiên bản SCD2)."),
    ("Repeat Customers",
     f"CALCULATE ( COUNTROWS ( FILTER ( VALUES ( {F}[customer_id] ), [Orders] >= 2 ) ), {DONE} )",
     FMT_INT, "4. Customer", "Số khách có ≥ 2 giao dịch Completed trong kỳ (BR11)."),
    ("Repeat Customer Rate %", "DIVIDE ( [Repeat Customers], [Active Customers] )", FMT_PCT, "4. Customer",
     "K24 – Khách mua lặp lại / K23."),
    ("Purchase Frequency", "DIVIDE ( [Orders], [Active Customers] )", FMT_DEC, "4. Customer", "K25 – K04 / K23."),
    ("Sales per Customer", "DIVIDE ( [Net Sales], [Active Customers] )", FMT_USD2, "4. Customer", "K26 – K01 / K23."),
    ("Median Recency (days)",
     f"VAR ref = DATE ( 2024, 12, 31 )\nVAR c =\n    CALCULATETABLE (\n"
     f"        ADDCOLUMNS ( VALUES ( {F}[customer_id] ), \"@last\", CALCULATE ( MAX ( {F}[date_key] ) ) ),\n"
     f"        {DONE}\n    )\nRETURN\n    MEDIANX (\n        c,\n"
     "        DATEDIFF ( DATE ( INT ( [@last] / 10000 ), MOD ( INT ( [@last] / 100 ), 100 ), MOD ( [@last], 100 ) ), ref, DAY )\n    )",
     FMT_INT, "4. Customer", "K27 – Trung vị số ngày từ lần mua gần nhất đến 31/12/2024 (BR12)."),
    ("Top 10% Customer Share %",
     f"VAR c =\n    CALCULATETABLE (\n        ADDCOLUMNS ( VALUES ( {F}[customer_id] ), \"@s\", [Net Sales] ),\n"
     f"        {DONE}\n    )\nVAR n = INT ( COUNTROWS ( c ) * 0.1 )\n"
     "RETURN DIVIDE ( SUMX ( TOPN ( n, c, [@s], DESC ), [@s] ), [Net Sales] )",
     FMT_PCT, "4. Customer", "K28 – Doanh thu của 10% khách chi tiêu cao nhất / K01."),
    ("Customers 2023 & 2024",
     f"VAR c23 = CALCULATETABLE ( VALUES ( {F}[customer_id] ), {DONE}, REMOVEFILTERS ( DIM_DATE ), DIM_DATE[Year] = 2023 )\n"
     f"VAR c24 = CALCULATETABLE ( VALUES ( {F}[customer_id] ), {DONE}, REMOVEFILTERS ( DIM_DATE ), DIM_DATE[Year] = 2024 )\n"
     "RETURN COUNTROWS ( INTERSECT ( c23, c24 ) )",
     FMT_INT, "4. Customer", "C3 – Số khách năm 2023 quay lại mua trong năm 2024."),
    ("New Customers 2024",
     f"VAR c23 = CALCULATETABLE ( VALUES ( {F}[customer_id] ), {DONE}, REMOVEFILTERS ( DIM_DATE ), DIM_DATE[Year] = 2023 )\n"
     f"VAR c24 = CALCULATETABLE ( VALUES ( {F}[customer_id] ), {DONE}, REMOVEFILTERS ( DIM_DATE ), DIM_DATE[Year] = 2024 )\n"
     "RETURN COUNTROWS ( EXCEPT ( c24, c23 ) )",
     FMT_INT, "4. Customer", "BR19 – Khách có giao dịch đầu tiên trong năm 2024."),
    ("Promotion Usage Rate %", "DIVIDE ( CALCULATE ( [Orders], DIM_PROMOTION[promotion_active] = 1 ), [Orders] )",
     FMT_PCT, "4. Customer", "K29 – Giao dịch có khuyến mãi / K04 (BR16)."),
    ("Coupon Usage Rate %", "DIVIDE ( CALCULATE ( [Orders], DIM_PROMOTION[coupon_used] = 1 ), [Orders] )",
     FMT_PCT, "4. Customer", "K30 – Giao dịch dùng coupon / K04 (BR16)."),
    ("Online Share %", "DIVIDE ( CALCULATE ( [Net Sales], DIM_CHANNEL[is_online] = 1 ), [Net Sales] )",
     FMT_PCT, "4. Customer", "K31 – Doanh thu kênh online / K01 (BR15)."),
    ("Member Sales Share %",
     "DIVIDE ( CALCULATE ( [Net Sales], DIM_CUSTOMER[loyalty_program_member] = 1 ), [Net Sales] )",
     FMT_PCT, "4. Customer", "K32 – Doanh thu của khách là hội viên / K01."),
    ("Member Order Share %",
     "DIVIDE ( CALCULATE ( [Orders], DIM_CUSTOMER[loyalty_program_member] = 1 ), [Orders] )",
     FMT_PCT, "4. Customer", "C9 – Số đơn của hội viên / K04."),
]


def tmdl_desc(text, indent):
    return "".join(f"{indent}/// {line}\n" for line in text.split("\n"))


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


def build_model():
    d = SM / "definition"
    write(SM / "definition.pbism", json.dumps({
        "$schema": "https://developer.microsoft.com/json-schemas/fabric/item/semanticModel/definitionProperties/1.0.0/schema.json",
        "version": "4.2", "settings": {}}, indent=2))

    write(d / "database.tmdl", "database\n\tcompatibilityLevel: 1600\n\n")

    refs = "".join(f"ref table {q(t['name'])}\n" for t in TABLES) + "ref table _Measures\n"
    write(d / "model.tmdl",
          "model Model\n"
          "\tculture: en-US\n"
          "\tdefaultPowerBIDataSourceVersion: powerBI_V3\n"
          "\tsourceQueryCulture: vi-VN\n"
          "\tdataAccessOptions\n\t\tlegacyRedirects\n\t\treturnErrorValuesAsNull\n\n"
          "annotation PBI_QueryOrder = " + json.dumps(["SqlServer", "Database"] + [t["name"] for t in TABLES] + ["_Measures"]) + "\n\n"
          "annotation __PBI_TimeIntelligenceEnabled = 0\n\n"
          + refs)

    write(d / "expressions.tmdl",
          "/// Tên SQL Server chứa Supermarket_DDS (đổi nếu máy dùng instance khác, ví dụ localhost\\SQLEXPRESS)\n"
          'expression SqlServer = "localhost" meta [IsParameterQuery=true, Type="Text", IsParameterQueryRequired=true]\n'
          f"\tlineageTag: {guid('expr', 'SqlServer')}\n\n"
          "\tannotation PBI_ResultType = Text\n\n"
          "/// Kho dữ liệu đích (DDS)\n"
          'expression Database = "Supermarket_DDS" meta [IsParameterQuery=true, Type="Text", IsParameterQueryRequired=true]\n'
          f"\tlineageTag: {guid('expr', 'Database')}\n\n"
          "\tannotation PBI_ResultType = Text\n\n")

    for t in TABLES:
        s = tmdl_desc(t["desc"], "")
        s += f"table {q(t['name'])}\n\tlineageTag: {guid('t', t['name'])}\n"
        if t.get("data_category"):
            s += f"\tdataCategory: {t['data_category']}\n"
        s += "\n"
        for c in t["cols"]:
            s += f"\tcolumn {q(c['name'])}\n"
            s += f"\t\tdataType: {c['dtype']}\n"
            if c.get("hidden"):
                s += "\t\tisHidden\n"
            if c.get("key"):
                s += "\t\tisKey\n"
            if c.get("fmt"):
                s += f"\t\tformatString: {c['fmt']}\n"
            elif c["dtype"] == "int64":
                s += "\t\tformatString: 0\n"
            s += f"\t\tlineageTag: {guid('c', t['name'], c['name'])}\n"
            s += "\t\tsummarizeBy: none\n"
            s += f"\t\tsourceColumn: {c['src']}\n"
            if c.get("sort"):
                sort_name = next(x["name"] for x in t["cols"] if x["src"] == c["sort"] or x["name"] == c["sort"])
                s += f"\t\tsortByColumn: {q(sort_name)}\n"
            s += "\n\t\tannotation SummarizationSetBy = Automatic\n\n"
        for hname, levels in t.get("hier", []):
            s += f"\thierarchy {q(hname)}\n\t\tlineageTag: {guid('h', t['name'], hname)}\n\n"
            for lname, cname in levels:
                s += f"\t\tlevel {q(lname)}\n\t\t\tlineageTag: {guid('l', t['name'], hname, lname)}\n\t\t\tcolumn: {q(cname)}\n\n"
        s += f"\tpartition {q(t['name'])} = m\n\t\tmode: import\n\t\tsource =\n"
        s += "".join(f"\t\t\t\t{line}\n" for line in t["m"])
        s += "\n\tannotation PBI_ResultType = Table\n"
        write(d / "tables" / f"{t['name']}.tmdl", s)

    # Bảng chứa measure
    s = "/// Toàn bộ KPI của Data Modeling Doc mục 2.5 (K01 – K32).\ntable _Measures\n"
    s += f"\tlineageTag: {guid('t', '_Measures')}\n\n"
    for name, dax, fmt, folder, desc in MEASURES:
        s += tmdl_desc(desc, "\t")
        lines = dax.split("\n")
        if len(lines) == 1:
            s += f"\tmeasure {q(name)} = {dax}\n"
        else:
            s += f"\tmeasure {q(name)} =\n" + "".join(f"\t\t\t{ln}\n" for ln in lines)
        if fmt:
            s += f"\t\tformatString: {fmt}\n"
        s += f"\t\tdisplayFolder: {folder}\n\t\tlineageTag: {guid('m', name)}\n\n"
    s += ("\tcolumn Dummy\n\t\tdataType: string\n\t\tisHidden\n"
          f"\t\tlineageTag: {guid('c', '_Measures', 'Dummy')}\n\t\tsummarizeBy: none\n\t\tsourceColumn: Dummy\n\n"
          "\t\tannotation SummarizationSetBy = Automatic\n\n"
          "\tpartition _Measures = m\n\t\tmode: import\n\t\tsource =\n"
          "\t\t\t\tlet\n\t\t\t\t    Source = #table(type table [Dummy = text], {})\n\t\t\t\tin\n\t\t\t\t    Source\n\n"
          "\tannotation PBI_ResultType = Table\n")
    write(d / "tables" / "_Measures.tmdl", s)

    r = ""
    for fcol, dim, dcol in RELATIONSHIPS:
        r += f"relationship {guid('r', dim)}\n\tfromColumn: {F}.{fcol}\n\ttoColumn: {dim}.{dcol}\n\n"
    write(d / "relationships.tmdl", r)


# ---------------------------------------------------------------------------------------------------------------------
# 2. REPORT (PBIR)
# ---------------------------------------------------------------------------------------------------------------------
def lit(v):
    if isinstance(v, bool):
        return {"expr": {"Literal": {"Value": "true" if v else "false"}}}
    if isinstance(v, (int, float)):
        return {"expr": {"Literal": {"Value": f"{v}D"}}}
    return {"expr": {"Literal": {"Value": "'" + v.replace("'", "''") + "'"}}}


def fld(ref):
    """'T[Col]' -> cột; '[Measure]' -> measure trong _Measures."""
    if ref.startswith("["):
        name = ref[1:-1]
        return ({"Measure": {"Expression": {"SourceRef": {"Entity": "_Measures"}}, "Property": name}},
                f"_Measures.{name}", name)
    table, name = ref[:-1].split("[")
    return ({"Column": {"Expression": {"SourceRef": {"Entity": table}}, "Property": name}}, f"{table}.{name}", name)


def proj(ref):
    f, qref, native = fld(ref)
    return {"field": f, "queryRef": qref, "nativeQueryRef": native}


class Page:
    def __init__(self, pid, title):
        self.pid, self.title, self.visuals = pid, title, []

    def add(self, vtype, x, y, w, h, roles=None, title=None, sort=None, objects=None, extra=None):
        name = f"{self.pid}_{len(self.visuals):02d}"
        visual = {"visualType": vtype}
        if roles:
            visual["query"] = {"queryState": {role: {"projections": [proj(r) for r in refs]}
                                              for role, refs in roles.items()}}
            if sort:
                ref, direction = sort
                visual["query"]["sortDefinition"] = {
                    "sort": [{"field": fld(ref)[0], "direction": direction}], "isDefaultSort": True}
        if objects:
            visual["objects"] = objects
        vco = {}
        if title:
            vco["title"] = [{"properties": {"show": lit(True), "text": lit(title)}}]
        if vco:
            visual["visualContainerObjects"] = vco
        visual["drillFilterOtherVisuals"] = True
        if extra:
            visual.update(extra)
        self.visuals.append({
            "$schema": f"{SCHEMA}/visualContainer/1.8.0/schema.json",
            "name": name,
            "position": {"x": x, "y": y, "z": len(self.visuals) * 1000, "height": h, "width": w,
                         "tabOrder": len(self.visuals) * 1000},
            "visual": visual,
        })

    # --- tiện ích bố cục
    def header(self, subtitle):
        self.add("textbox", 20, 4, 1240, 62, extra={"objects": {"general": [{"properties": {"paragraphs": [
            {"textRuns": [{"value": self.title, "textStyle": {"fontWeight": "bold", "fontSize": "16pt"}}]},
            {"textRuns": [{"value": subtitle, "textStyle": {"fontSize": "9pt", "color": "#605E5C"}}]},
        ]}}]}})

    def slicers(self, refs):
        w = (1240 - 10 * (len(refs) - 1)) / len(refs)
        for i, ref in enumerate(refs):
            self.add("slicer", 20 + i * (w + 10), 70, w, 56, roles={"Values": [ref]},
                     objects={"data": [{"properties": {"mode": lit("Dropdown")}}]})

    def cards(self, measures, y=132, h=92):
        w = (1240 - 10 * (len(measures) - 1)) / len(measures)
        for i, m in enumerate(measures):
            self.add("card", 20 + i * (w + 10), y, w, h, roles={"Values": [m]},
                     objects={"labels": [{"properties": {"fontSize": lit(18), "labelDisplayUnits": lit(1)}}],
                              "categoryLabels": [{"properties": {"fontSize": lit(10)}}]})


TOP = 234          # đỉnh vùng biểu đồ
ROW2 = 474         # hàng biểu đồ thứ hai
H1, H2 = 230, 236  # chiều cao hai hàng

SLICERS = ["DIM_DATE[Year]", "DIM_STORE[Store Region]", "DIM_PRODUCT[Department]", "DIM_CUSTOMER[Customer Segment]"]


def build_pages():
    pages = []

    # Data Modeling Doc mục 2.2, 2.3, 4.1: 3 dashboard + 1 trang phân tích khách hàng; tối đa 6 biểu đồ chính / trang (4.6).
    W3 = (1240 - 20) / 3          # 3 biểu đồ / hàng
    X3 = [20, 20 + W3 + 10, 20 + 2 * (W3 + 10)]

    # Dashboard 1 – Sales Performance (MT1, Ban giám đốc)
    p = Page("dashboard1", "Dashboard 1 – Hiệu quả bán hàng")
    p.header("S1 – S6 · K01 – K08 · Doanh thu, lợi nhuận chỉ tính giao dịch Completed (BR01) · YoY chỉ có cho 2024")
    p.slicers(["DIM_DATE[Year]", "DIM_STORE[Store Region]", "DIM_STORE[Store Type]", "DIM_PRODUCT[Department]"])
    p.cards(["[Net Sales]", "[Gross Profit]", "[Profit Margin %]", "[Orders]", "[AOV]", "[Units Sold]"])
    p.add("lineChart", 20, TOP, 610, H1, {"Category": ["DIM_DATE[Year Month]"], "Y": ["[Net Sales]", "[Gross Profit]"]},
          "S1 – Doanh thu và lợi nhuận gộp theo tháng", sort=("DIM_DATE[Year Month]", "Ascending"))
    p.add("pivotTable", 640, TOP, 620, H1,
          {"Rows": ["DIM_DATE[Year]", "DIM_DATE[Month]"],
           "Values": ["[Net Sales]", "[Gross Profit]", "[Profit Margin %]", "[Orders]", "[Sales MoM %]", "[Sales YoY %]"]},
          "S1, S2 – Năm › Tháng, so sánh MoM và YoY")
    W4 = (1240 - 30) / 4
    p.add("clusteredBarChart", 20, ROW2, W4, H2, {"Category": ["DIM_STORE[Store Region]"], "Y": ["[Net Sales]"]},
          "S3 – Doanh thu theo khu vực", sort=("[Net Sales]", "Descending"))
    p.add("donutChart", 20 + (W4 + 10), ROW2, W4, H2, {"Category": ["DIM_PRODUCT[Department]"], "Y": ["[Net Sales]"]},
          "S4 – Tỷ trọng doanh thu theo ngành hàng", sort=("[Net Sales]", "Descending"),
          objects={"legend": [{"properties": {"show": lit(False)}}],
                   "labels": [{"properties": {"labelStyle": lit("Category, percent of total")}}]})
    p.add("clusteredColumnChart", 20 + 2 * (W4 + 10), ROW2, W4, H2, {"Category": ["DIM_DATE[Day Name]"], "Y": ["[AOV]"]},
          "S5 – AOV theo thứ trong tuần", sort=("DIM_DATE[Day Name]", "Ascending"))
    p.add("clusteredBarChart", 20 + 3 * (W4 + 10), ROW2, W4, H2, {"Category": ["DIM_CHANNEL[Sales Channel]"], "Y": ["[AOV]"]},
          "S6 – AOV theo kênh bán", sort=("[AOV]", "Descending"))
    pages.append(p)

    # Dashboard 2 – Product & Pricing (MT2, Quản lý ngành hàng)
    p = Page("dashboard2", "Dashboard 2 – Sản phẩm, giá và chiết khấu")
    p.header("P1 – P6 · K09 – K14 · Sản phẩm kém hiệu quả: tổng lợi nhuận gộp < 0 trong kỳ (BR10) · Chiết khấu cao ≥ 30% (BR08)")
    p.slicers(["DIM_DATE[Year]", "DIM_STORE[Store Region]", "DIM_PRODUCT[Department]", "DIM_PRODUCT[Brand Type]"])
    p.cards(["[Pareto Top 20% Share %]", "[Loss-making Products]", "[Loss-making Products Profit]", "[Avg Discount %]",
             "[High Discount Sales Share %]", "[Avg Selling Price]"])
    p.add("treemap", X3[0], TOP, W3, H1, {"Group": ["DIM_PRODUCT[Department]", "DIM_PRODUCT[Category]"], "Values": ["[Net Sales]"]},
          "P1 – Cơ cấu doanh thu Ngành hàng › Danh mục")
    p.add("clusteredBarChart", X3[1], TOP, W3, H1, {"Category": ["DIM_PRODUCT[Category]"], "Y": ["[Profit Margin %]"]},
          "P4 – Biên lợi nhuận theo danh mục (thấp → cao)", sort=("[Profit Margin %]", "Ascending"))
    p.add("lineClusteredColumnComboChart", X3[2], TOP, W3, H1,
          {"Category": ["DIM_PRODUCT[Discount Band]"], "Y": ["[Profit Margin %]"], "Y2": ["[Loss Rate %]"]},
          "P5 – Biên LN (cột) và tỷ lệ giao dịch lỗ (đường)", sort=("DIM_PRODUCT[Discount Band]", "Ascending"))
    p.add("tableEx", X3[0], ROW2, W3, H2,
          {"Values": ["[Product Rank by Sales]", "DIM_PRODUCT[Product Name]", "[Net Sales]", "[Gross Profit]", "[Units Sold]"]},
          "P2 – Xếp hạng sản phẩm (bấm tiêu đề cột để đổi tiêu chí)", sort=("[Net Sales]", "Descending"))
    p.add("tableEx", X3[1], ROW2, W3, H2,
          {"Values": ["DIM_PRODUCT[Product Name]", "DIM_PRODUCT[Category]", "[Loss Product Sales]", "[Loss Product Profit]"]},
          "P3 – Danh sách sản phẩm kém hiệu quả", sort=("[Loss Product Profit]", "Ascending"))
    p.add("clusteredColumnChart", X3[2], ROW2, W3, H2,
          {"Category": ["DIM_PRODUCT[Price Gap Band]"], "Y": ["[Profit Margin %]"]},
          "P6 – Biên LN theo giá so với đối thủ", sort=("DIM_PRODUCT[Price Gap Band]", "Ascending"))
    pages.append(p)

    # Dashboard 3 – Operational Risk (MT3, Quản lý vận hành / khu vực)
    p = Page("dashboard3", "Dashboard 3 – Rủi ro vận hành")
    p.header("O1 – O5 · K15 – K22 · Cảnh báo BR14: Đỏ < 50%, Vàng < 70% doanh thu tháng TB của chính cửa hàng · "
             "Chọn một dòng cảnh báo để lọc các biểu đồ khác")
    p.slicers(["DIM_DATE[Year]", "DIM_STORE[Store Region]", "DIM_STORE[Store Type]", "DIM_PRODUCT[Department]"])
    p.cards(["[Red Alerts]", "[Yellow Alerts]", "[Loss Rate %]", "[Loss Amount]", "[High Discount Sales Share %]",
             "[Return Rate %]", "[Complaint Rate %]", "[Avg Checkout Wait (min)]", "[Payment Failure Rate %]"])
    p.add("tableEx", 20, TOP, 480, H1 + H2 + 10,
          {"Values": ["DIM_STORE[Store ID]", "DIM_DATE[Year Month]", "[Alert Level]", "[Alert Net Sales]",
                      "[Alert Store Avg]", "[Alert Ratio %]"]},
          "O1 – Bảng cảnh báo cửa hàng – tháng", sort=("[Alert Ratio %]", "Ascending"))
    W2 = (1260 - 510 - 10) / 2
    XR = [510, 510 + W2 + 10]
    p.add("clusteredColumnChart", XR[0], TOP, W2, H1, {"Category": ["DIM_PRODUCT[Discount Band]"], "Y": ["[Loss Rate %]"]},
          "O2 – Tỷ lệ giao dịch lỗ theo nhóm chiết khấu", sort=("DIM_PRODUCT[Discount Band]", "Ascending"))
    p.add("lineChart", XR[1], TOP, W2, H1, {"Category": ["DIM_DATE[Year Month]"], "Y": ["[Loss Orders]"]},
          "O2 – Số giao dịch lỗ theo tháng", sort=("DIM_DATE[Year Month]", "Ascending"))
    p.add("clusteredColumnChart", XR[0], ROW2, W2, H2,
          {"Category": ["DIM_PRODUCT[Department]"], "Y": ["[Return Rate %]", "[Complaint Rate %]"]},
          "O4 – Tỷ lệ trả hàng và khiếu nại theo ngành hàng", sort=("[Return Rate %]", "Descending"))
    p.add("clusteredBarChart", XR[1], ROW2, W2, H2,
          {"Category": ["DIM_PAYMENT[Payment Method]"], "Y": ["[Payment Failure Rate %]"], "Series": ["DIM_CHANNEL[Channel Group]"]},
          "O5 – Tỷ lệ Failed/Pending theo phương thức và kênh", sort=("[Payment Failure Rate %]", "Descending"))
    pages.append(p)

    # 5. Khách hàng
    p = Page("customer", "Phân tích khách hàng")
    p.header("C1 – C11 · K23 – K32 · Khách đếm theo customer_id qua mọi phiên bản SCD2 · Mua lặp lại: ≥ 2 giao dịch Completed (BR11)")
    p.slicers(["DIM_DATE[Year]", "DIM_STORE[Store Region]", "DIM_CUSTOMER[Customer Segment]", "DIM_CUSTOMER[Membership Tier]"])
    p.cards(["[Active Customers]", "[Repeat Customer Rate %]", "[Purchase Frequency]", "[Sales per Customer]",
             "[Top 10% Customer Share %]", "[Customers 2023 & 2024]", "[Online Share %]", "[Member Sales Share %]"])
    p.add("clusteredBarChart", 20, TOP, 400, H1, {"Category": ["DIM_CUSTOMER[Customer Segment]"], "Y": ["[Net Sales]"]},
          "C1 – Doanh thu theo phân khúc khách", sort=("[Net Sales]", "Descending"))
    p.add("clusteredColumnChart", 430, TOP, 400, H1, {"Category": ["DIM_CUSTOMER[Age Group]"], "Y": ["[Active Customers]"]},
          "C1 – Số khách theo nhóm tuổi", sort=("DIM_CUSTOMER[Age Group]", "Ascending"))
    p.add("clusteredColumnChart", 840, TOP, 420, H1, {"Category": ["DIM_TIME[Shopping Period]"], "Y": ["[Orders]"]},
          "C5 – Số đơn theo buổi trong ngày", sort=("DIM_TIME[Shopping Period]", "Ascending"))
    p.add("clusteredBarChart", 20, ROW2, 400, H2, {"Category": ["DIM_SHOPPING_MISSION[Shopping Mission]"], "Y": ["[AOV]"]},
          "C7 – AOV theo mục đích mua sắm", sort=("[AOV]", "Descending"))
    p.add("clusteredBarChart", 430, ROW2, 400, H2,
          {"Category": ["DIM_PROMOTION[Promotion Type]"], "Y": ["[AOV]"]},
          "C8 – AOV theo loại khuyến mãi", sort=("[AOV]", "Descending"))
    p.add("clusteredBarChart", 840, ROW2, 420, H2,
          {"Category": ["DIM_MARKETING[Marketing Channel]"], "Y": ["[Net Sales]"]},
          "C11 – Doanh thu theo kênh marketing", sort=("[Net Sales]", "Descending"))
    pages.append(p)
    return pages


def build_report():
    write(RP / "definition.pbir", json.dumps({
        "$schema": "https://developer.microsoft.com/json-schemas/fabric/item/report/definitionProperties/2.0.0/schema.json",
        "version": "4.0",
        "datasetReference": {"byPath": {"path": f"../{NAME}.SemanticModel"}}}, indent=2))
    d = RP / "definition"
    write(d / "version.json", json.dumps({"$schema": f"{SCHEMA}/versionMetadata/1.0.0/schema.json", "version": "2.0.0"},
                                         indent=2))
    write(d / "report.json", json.dumps({
        "$schema": f"{SCHEMA}/report/1.3.0/schema.json",
        "themeCollection": {"baseTheme": {"name": THEME, "reportVersionAtImport": "5.68", "type": "SharedResources"}},
        "layoutOptimization": "None",
        "resourcePackages": [{"name": "SharedResources", "type": "SharedResources",
                              "items": [{"name": THEME, "path": f"BaseThemes/{THEME}.json", "type": "BaseTheme"}]}],
        "settings": {"useStylableVisualContainerHeader": True, "defaultDrillFilterOtherVisuals": True,
                     "allowChangeFilterTypes": True, "useEnhancedTooltips": True, "useDefaultAggregateDisplayName": True},
    }, indent=2))
    theme_dst = RP / "StaticResources" / "SharedResources" / "BaseThemes" / f"{THEME}.json"
    theme_dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(PBI_THEMES / f"{THEME}.json", theme_dst)

    pages = build_pages()
    write(d / "pages" / "pages.json", json.dumps({
        "$schema": f"{SCHEMA}/pagesMetadata/1.1.0/schema.json",
        "pageOrder": [p.pid for p in pages], "activePageName": pages[0].pid}, indent=2))
    for p in pages:
        pd = d / "pages" / p.pid
        write(pd / "page.json", json.dumps({
            "$schema": f"{SCHEMA}/page/1.5.0/schema.json",
            "name": p.pid, "displayName": p.title, "displayOption": "FitToPage", "height": 720, "width": 1280},
            ensure_ascii=False, indent=2))
        for v in p.visuals:
            write(pd / "visuals" / v["name"] / "visual.json", json.dumps(v, ensure_ascii=False, indent=2))


def main():
    for sub in (SM, RP):
        if sub.exists():
            shutil.rmtree(sub)
    build_model()
    build_report()
    write(OUT / f"{NAME}.pbip", json.dumps({
        "$schema": "https://developer.microsoft.com/json-schemas/fabric/pbip/pbipProperties/1.0.0/schema.json",
        "version": "1.0", "artifacts": [{"report": {"path": f"{NAME}.Report"}}],
        "settings": {"enableAutoRecovery": True}}, indent=2))
    write(OUT / ".gitignore", "**/.pbi/localSettings.json\n**/.pbi/cache.abf\n")
    n_vis = sum(1 for _ in RP.rglob("visual.json"))
    print(f"OK: {len(TABLES) + 1} bảng, {len(MEASURES)} measure, {len(RELATIONSHIPS)} quan hệ, {n_vis} visual -> {OUT}")


if __name__ == "__main__":
    main()

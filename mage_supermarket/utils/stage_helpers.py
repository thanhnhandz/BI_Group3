"""
Tiện ích dùng chung cho pipeline source_to_stage.

- STAGE_COLUMNS: 78 cột được đưa vào Stage theo từ điển dữ liệu (doc mục 3.3, quy tắc R14).
- connect(): mở kết nối SQL Server bằng thông tin trong file .env
  (container Mage.ai được chạy với --env-file .env).
"""
import os
import pyodbc

# ---------------------------------------------------------------------------
# 78 cột nguồn đưa vào Stage (doc mục 3.3). Thứ tự = thứ tự cột trong stg_sales.
# ---------------------------------------------------------------------------
STAGE_COLUMNS = [
    # Định danh và thời gian (19)
    "transaction_id", "customer_id", "store_id", "product_id", "transaction_date",
    "transaction_time", "shopping_hour", "shopping_period", "day_of_week", "day_name",
    "week_number", "month", "month_name", "quarter", "year", "is_weekend", "is_holiday",
    "holiday_name", "season",
    # Khách hàng (14)
    "customer_age", "customer_gender", "customer_marital_status", "customer_education",
    "customer_occupation", "household_size", "number_of_children", "customer_area_type",
    "customer_region", "customer_segment", "membership_tier", "customer_membership_status",
    "loyalty_program_member", "customer_since_year",
    # Cửa hàng (8)
    "store_region", "store_city", "store_type", "store_area_type", "store_age_years",
    "number_of_checkout_counters", "number_of_self_checkout_counters", "store_operational_status",
    # Sản phẩm (14)
    "product_name", "product_department", "product_category", "product_subcategory", "brand",
    "brand_type", "product_type", "product_segment", "country_of_origin", "product_status",
    "unit_cost", "regular_price", "discount_percent", "price_difference_from_competitor",
    # Giá trị và bối cảnh giao dịch (23)
    "quantity", "quantity_sold", "gross_sales", "discount_amount", "net_sales", "sales_revenue",
    "tax_amount", "cost_of_goods_sold", "gross_profit", "payment_status", "payment_method",
    "sales_channel", "promotion_active", "promotion_type", "coupon_used", "marketing_channel",
    "campaign_response", "shopping_mission", "return_flag", "return_quantity", "complaint_flag",
    "complaint_category", "checkout_wait_time_minutes",
]

INT_COLUMNS = [
    "shopping_hour", "day_of_week", "week_number", "month", "quarter", "year", "customer_age",
    "household_size", "number_of_children", "customer_since_year", "store_age_years",
    "number_of_checkout_counters", "number_of_self_checkout_counters", "discount_percent",
    "quantity", "quantity_sold", "return_quantity",
]
FLOAT_COLUMNS = [
    "unit_cost", "regular_price", "price_difference_from_competitor", "gross_sales",
    "discount_amount", "net_sales", "sales_revenue", "tax_amount", "cost_of_goods_sold",
    "gross_profit", "checkout_wait_time_minutes",
]
AUDIT_COLUMNS = ["etl_run_id", "load_timestamp", "source_file"]


def _env(name, default=None):
    """Đọc biến môi trường; bỏ dấu nháy nếu .env có ghi "..." (docker --env-file giữ nguyên nháy)."""
    value = os.getenv(name, default)
    if value is None:
        raise RuntimeError(f"Thiếu biến môi trường {name} (kiểm tra file .env)")
    return value.strip().strip('"').strip("'")


def connect(database_env: str) -> pyodbc.Connection:
    """database_env: 'SQL_DB_STAGE' hoặc 'SQL_DB_DDS'."""
    password = _env("SQL_PASSWORD").replace("}", "}}")  # escape cho chuỗi kết nối ODBC
    conn_str = (
        f"DRIVER={{{_env('SQL_DRIVER_DOCKER', 'ODBC Driver 18 for SQL Server')}}};"
        f"SERVER={_env('SQL_HOST_DOCKER', 'host.docker.internal')},{_env('SQL_PORT', '1433')};"
        f"DATABASE={_env(database_env)};"
        f"UID={_env('SQL_USER')};PWD={{{password}}};"
        "Encrypt=yes;TrustServerCertificate=yes;"
    )
    return pyodbc.connect(conn_str, timeout=15)

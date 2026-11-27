"""
BƯỚC 1 – KIỂM CHỨNG SỐ LIỆU TRONG "Data Modeling Doc.docx"

Đọc trực tiếp file supermarket_large_dataset.csv, tính lại các con số mà doc
đã ghi (mục 1.2.2, 2.7, 2.8, 3.1 – 3.9, BR01 – BR19, R01 – R14, 5.5) rồi so sánh.

Cách chạy (trong thư mục Miniproject):
    python scripts/01_kiem_chung_doc.py

Kết quả:
    - In bảng tóm tắt ra màn hình
    - Ghi chi tiết vào ket_qua_kiem_chung.md

Quy ước "nền tính" (base):
    - "mọi dòng"  : cả 120.000 dòng, chưa sửa lỗi (dữ liệu gốc)
    - "đã sửa"    : cả 120.000 dòng, sau khi áp dụng R05 (sửa 1.200 dòng lỗi số lượng)
    - "Completed" : chỉ giao dịch payment_status = Completed, sau R05 (BR01) –
                    đây là nền mặc định cho các KPI ở mục 3.9
Nếu doc không ghi rõ nền, script tính theo nhiều nền và báo nền nào khớp.
"""

from pathlib import Path
import math
import sys
import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
# Mặc định đọc CSV ở thư mục gốc project; có thể truyền đường dẫn khác:
#   python scripts/01_kiem_chung_doc.py D:\du_lieu\supermarket_large_dataset.csv
CSV = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "supermarket_large_dataset.csv"
OUT = ROOT / "ket_qua_kiem_chung.md"

# ---------------------------------------------------------------------------
# Công cụ so sánh
# ---------------------------------------------------------------------------
rows = []


def fmt(v, dec):
    """Định dạng số kiểu Việt Nam: 1.234,56"""
    if isinstance(v, (tuple, list)):
        return " – ".join(fmt(x, dec) for x in v)
    if isinstance(v, (str, bool)) or v is None:
        return str(v)
    s = f"{v:,.{dec}f}"
    return s.replace(",", "_").replace(".", ",").replace("_", ".")


def _close(a, b, dec):
    if isinstance(b, (tuple, list)):
        return isinstance(a, (tuple, list)) and len(a) == len(b) and all(
            _close(x, y, dec) for x, y in zip(a, b))
    if isinstance(b, (str, bool)) or isinstance(a, (str, bool)):
        return a == b
    return abs(float(a) - float(b)) <= 0.5 * 10 ** (-dec) + 1e-9


def chk(muc, noi_dung, doc, actual, dec=0):
    """
    muc      : mục trong doc (vd "3.9 S1")
    noi_dung : mô tả ngắn
    doc      : giá trị doc ghi
    actual   : giá trị tính ra, hoặc dict {nền: giá trị} – nền đầu tiên là nền chính
    dec      : số chữ số thập phân doc dùng (để làm tròn khi so)
    """
    if not isinstance(actual, dict):
        actual = {"": actual}
    bases = list(actual.items())
    main_base, main_val = bases[0]
    if _close(main_val, doc, dec):
        status, note, shown = "✅", "", main_val
    else:
        hit = [(b, v) for b, v in bases[1:] if _close(v, doc, dec)]
        if hit:
            status, note, shown = "✅*", f"khớp khi tính trên nền **{hit[0][0]}**", hit[0][1]
        else:
            status, shown = "❌", main_val
            note = "; ".join(f"{b}: {fmt(v, dec)}" for b, v in bases if b) or ""
    if status != "✅*" and main_base:
        note = (f"nền {main_base}" + ("; " + note if note and status == "❌" else "")) \
            if status == "✅" else note
    rows.append(dict(muc=muc, noi_dung=noi_dung, doc=fmt(doc, dec),
                     tinh_ra=fmt(shown, dec), kq=status, ghi_chu=note))


def pct(a, b):
    return a / b * 100 if b else float("nan")


# ---------------------------------------------------------------------------
# Đọc dữ liệu
# ---------------------------------------------------------------------------
print("Đang đọc CSV ...")
df = pd.read_csv(CSV, low_memory=False)
N_COLS = df.shape[1]  # đếm trước khi script thêm cột phụ
df["transaction_date"] = pd.to_datetime(df["transaction_date"])
yes =lambda col: df[col].eq("Yes")

# ---- Áp dụng R05: sửa 1.200 dòng có quantity bị phóng đại -------------------
bad = df["quantity"] != df["quantity_sold"]
f = df.copy()
k = (f["sales_revenue"] / f["net_sales"]).where(bad, 1.0)
f.loc[bad, "quantity"] = f.loc[bad, "quantity_sold"]
f.loc[bad, "net_sales"] = f.loc[bad, "sales_revenue"]
for col in ["gross_sales", "discount_amount", "tax_amount"]:
    f[col] = f[col] * k
f["gross_profit"] = f["net_sales"] - f["cost_of_goods_sold"]

# ---- BR01: chỉ giao dịch Completed ----------------------------------------
c = f[f["payment_status"] == "Completed"].copy()
N_ALL, N_C = len(df), len(c)

# Các cột phân nhóm dùng chung
AGE_BINS = [18, 25, 35, 45, 55, 65, 200]
AGE_LBL = ["18-24", "25-34", "35-44", "45-54", "55-64", "65+"]
for d in (df, f, c):
    d["age_group"] = pd.cut(d["customer_age"], AGE_BINS, right=False, labels=AGE_LBL)
    d["disc_band"] = pd.cut(d["discount_percent"], [-1, 0, 10, 20, 30, 50],
                            labels=["0%", "5-10%", "15-20%", "25-30%", "40-50%"])
    d["ym"] = d["transaction_date"].dt.to_period("M")


def aov(d):
    return d["net_sales"].sum() / len(d)


def margin(d):
    return pct(d["gross_profit"].sum(), d["net_sales"].sum())


def by(d, key, fn):
    return d.groupby(key, observed=True).apply(fn, include_groups=False)


# ===========================================================================
# MỤC 3.1 – TỔNG QUAN BỘ DỮ LIỆU
# ===========================================================================
M = "3.1"
chk(M, "Số dòng", 120000, N_ALL)
chk(M, "Số cột", 323, N_COLS)
chk(M, "Ngày đầu", "2023-01-01", str(df["transaction_date"].min().date()))
chk(M, "Ngày cuối", "2024-12-30", str(df["transaction_date"].max().date()))
chk(M, "Số ngày có giao dịch", 730, df["transaction_date"].nunique())
chk(M, "Số dòng năm 2023", 60045, (df["year"] == 2023).sum())
chk(M, "Số dòng năm 2024", 59955, (df["year"] == 2024).sum())
chk(M, "country chỉ có USA", "USA", ",".join(df["country"].unique()))
chk(M, "Số khu vực cửa hàng", 5, df["store_region"].nunique())
chk(M, "Số giao dịch (transaction_id khác nhau)", 120000, df["transaction_id"].nunique())
ps = df["payment_status"].value_counts()
chk(M, "Completed", 113931, ps["Completed"])
chk(M, "Pending", 3633, ps["Pending"])
chk(M, "Failed", 2436, ps["Failed"])
chk(M, "Completed %", 94.94, pct(ps["Completed"], N_ALL), 2)
chk(M, "Pending %", 3.03, pct(ps["Pending"], N_ALL), 2)
chk(M, "Failed %", 2.03, pct(ps["Failed"], N_ALL), 2)
chk(M, "Số cửa hàng", 200, df["store_id"].nunique())
chk(M, "Số sản phẩm", 5000, df["product_id"].nunique())
chk(M, "Số khách hàng", 75799, df["customer_id"].nunique())
chk(M, "Số ngành hàng", 11, df["product_department"].nunique())
chk(M, "Số danh mục", 45, df["product_category"].nunique())
chk(M, "Số danh mục con (tên khác nhau)", 140, df["product_subcategory"].nunique())
chk(M, "Số thương hiệu", 130, df["brand"].nunique())
chk(M, "Dòng trùng hoàn toàn", 0, int(df.duplicated().sum()))
chk(M, "Số cột có giá trị thiếu", 28, int(df.isna().any().sum()))

# ===========================================================================
# MỤC 3.3 – TỪ ĐIỂN DỮ LIỆU
# ===========================================================================
M = "3.3"
chk(M, "customer_age min – max", (18, 85), (df["customer_age"].min(), df["customer_age"].max()))
chk(M, "customer_gender", "Female,Male,Other", ",".join(sorted(df["customer_gender"].unique())))
chk(M, "Số giá trị customer_marital_status", 4, df["customer_marital_status"].nunique())
chk(M, "Số giá trị customer_education", 4, df["customer_education"].nunique())
chk(M, "customer_education thiếu %", 6.91, pct(df["customer_education"].isna().sum(), N_ALL), 2)
chk(M, "Số giá trị customer_occupation", 9, df["customer_occupation"].nunique())
chk(M, "customer_occupation thiếu %", 3.04, pct(df["customer_occupation"].isna().sum(), N_ALL), 2)
chk(M, "household_size min – max", (1, 6), (df["household_size"].min(), df["household_size"].max()))
chk(M, "number_of_children min – max", (0, 5), (df["number_of_children"].min(), df["number_of_children"].max()))
chk(M, "Số giá trị customer_area_type", 3, df["customer_area_type"].nunique())
chk(M, "Số vùng customer_region", 5, df["customer_region"].nunique())
chk(M, "customer_region ≠ store_region (% giao dịch)", 80.1,
    pct((df["customer_region"] != df["store_region"]).sum(), N_ALL), 1)
chk(M, "Số giá trị customer_segment", 8, df["customer_segment"].nunique())
chk(M, "membership_tier", "Bronze,Gold,Platinum,Silver", ",".join(sorted(df["membership_tier"].unique())))
if "loyalty_tier" in df:
    chk(M, "membership_tier trùng loyalty_tier (% dòng)", 100.0,
        pct((df["membership_tier"] == df["loyalty_tier"]).sum(), N_ALL), 1)
chk(M, "customer_membership_status thiếu %", 10.07,
    pct(df["customer_membership_status"].isna().sum(), N_ALL), 2)
chk(M, "loyalty_program_member = Yes (% giao dịch)", 70.0,
    {"mọi dòng": pct(yes("loyalty_program_member").sum(), N_ALL),
     "Completed": pct(c["loyalty_program_member"].eq("Yes").sum(), N_C)}, 1)
chk(M, "customer_since_year min – max", (2010, 2023),
    (df["customer_since_year"].min(), df["customer_since_year"].max()))

stores = df.drop_duplicates("store_id")
sr = stores["store_region"].value_counts()
for reg, n in {"Central": 36, "East": 50, "North": 36, "South": 44, "West": 34}.items():
    chk(M, f"Số cửa hàng khu vực {reg}", n, sr.get(reg, 0))
st = stores["store_type"].value_counts()
for t_, n in {"Supermarket": 74, "Neighborhood Store": 52, "Hypermarket": 31,
              "Express Store": 27, "Wholesale Store": 16}.items():
    chk(M, f"Số cửa hàng loại {t_}", n, st.get(t_, 0))
chk(M, "store_city", "City A,City B,City C,City D,City E", ",".join(sorted(df["store_city"].unique())))
chk(M, "store_age_years min – max", (1, 29), (df["store_age_years"].min(), df["store_age_years"].max()))
so = stores["store_operational_status"].value_counts()
for s_, n in {"Open": 192, "Temporarily Closed": 6, "Under Renovation": 2}.items():
    chk(M, f"Cửa hàng {s_}", n, so.get(s_, 0))

chk(M, "product_name dạng Product_xxxx (% dòng)", 100.0,
    pct(df["product_name"].astype(str).str.match(r"^Product_\w+$").sum(), N_ALL), 1)
chk(M, "brand_type", "Generic,National,Premium,Store Brand", ",".join(sorted(df["brand_type"].unique())))
chk(M, "product_type", "Fresh,Frozen,Non-Perishable,Perishable", ",".join(sorted(df["product_type"].unique())))
chk(M, "product_segment", "Budget,Premium,Standard", ",".join(sorted(df["product_segment"].unique())))
chk(M, "country_of_origin", "Domestic,Imported", ",".join(sorted(df["country_of_origin"].unique())))
chk(M, "product_status", "Active,Clearance,Discontinued", ",".join(sorted(df["product_status"].unique())))
chk(M, "discount_percent: các mức", "0,5,10,15,20,25,30,40,50",
    ",".join(str(x) for x in sorted(df["discount_percent"].unique())))
chk(M, "price_difference_from_competitor min – max", (-15.27, 21.87),
    (df["price_difference_from_competitor"].min(), df["price_difference_from_competitor"].max()), 2)

per = {"Early Morning": (0, 5), "Morning": (6, 11), "Afternoon": (12, 16),
       "Evening": (17, 20), "Late Night": (21, 23)}
exp_period = df["shopping_hour"].map(lambda h: next(k_ for k_, (a, b) in per.items() if a <= h <= b))
chk(M, "shopping_period khớp ranh giới giờ (số dòng sai)", 0, int((exp_period != df["shopping_period"]).sum()))
chk(M, "day_of_week: 0 = Monday (số dòng sai)", 0,
    int((df["day_of_week"] != df["transaction_date"].dt.dayofweek).sum()))
chk(M, "day_name khớp ngày (số dòng sai)", 0,
    int((df["day_name"] != df["transaction_date"].dt.day_name()).sum()))
mism = ((df["month"] != df["transaction_date"].dt.month) |
        (df["quarter"] != df["transaction_date"].dt.quarter) |
        (df["year"] != df["transaction_date"].dt.year)).sum()
chk(M, "month/quarter/year khớp ngày (số dòng sai)", 0, int(mism))
chk(M, "Số ngày lễ (holiday_name)", 9, df["holiday_name"].nunique())
chk(M, "Số phương thức thanh toán", 6, df["payment_method"].nunique())
chk(M, "sales_channel", "Click and Collect,Home Delivery,In Store,Mobile App,Website",
    ",".join(sorted(df["sales_channel"].unique())))
chk(M, "Số promotion_type (gồm No Promotion)", 8, df["promotion_type"].nunique())
inc = ((df["promotion_active"] == "No") != (df["promotion_type"] == "No Promotion")).sum()
chk(M, "promotion_active nhất quán với promotion_type (số dòng sai)", 0, int(inc))
chk(M, "coupon_used = Yes %", 14.0,
    {"mọi dòng": pct(yes("coupon_used").sum(), N_ALL),
     "Completed": pct(c["coupon_used"].eq("Yes").sum(), N_C)}, 1)
chk(M, "Số marketing_channel (gồm No Campaign)", 8, df["marketing_channel"].nunique())
chk(M, "Số mức campaign_response", 4, df["campaign_response"].nunique())
chk(M, "Số giá trị shopping_mission", 7, df["shopping_mission"].nunique())
chk(M, "Số dòng có trả hàng", 3673, int(yes("return_flag").sum()))
chk(M, "Số dòng có khiếu nại", 3571, int(yes("complaint_flag").sum()))
chk(M, "checkout_wait_time_minutes trung bình", 5.23,
    {"Completed": c["checkout_wait_time_minutes"].mean(),
     "mọi dòng": df["checkout_wait_time_minutes"].mean()}, 2)

# ===========================================================================
# MỤC 3.4 – CẤU TRÚC DỮ LIỆU NGUỒN (phụ thuộc hàm, quan hệ)
# ===========================================================================
M = "3.4"


def fd_violations(key, cols):
    """Số mã (key) có ít nhất 1 cột trong cols nhận > 1 giá trị"""
    cols = [x for x in cols if x in df]
    g = df.groupby(key)[cols].nunique()  # bỏ qua ô trống: ô trống xử lý riêng ở R10
    return int((g > 1).any(axis=1).sum()), cols


CUST_STABLE = ["customer_age", "customer_gender", "customer_marital_status", "customer_education",
               "customer_occupation", "household_size", "number_of_children", "customer_area_type",
               "customer_region", "customer_segment", "membership_tier", "customer_membership_status",
               "loyalty_program_member", "customer_since_year"]
STORE_STABLE = ["store_region", "store_city", "store_type", "store_area_type", "store_age_years",
                "number_of_checkout_counters", "number_of_self_checkout_counters",
                "store_operational_status"]
PROD_STABLE = ["product_name", "product_department", "product_category", "product_subcategory",
               "brand", "brand_type", "product_type", "product_segment", "country_of_origin",
               "product_status", "unit_cost", "regular_price", "discount_percent",
               "price_difference_from_competitor"]
for key, cols, name in [("customer_id", CUST_STABLE, "khách hàng"),
                        ("store_id", STORE_STABLE, "cửa hàng"),
                        ("product_id", PROD_STABLE, "sản phẩm")]:
    v, used = fd_violations(key, cols)
    chk(M, f"Thuộc tính ổn định của {name} ({len(used)} cột kiểm tra): số mã vi phạm", 0, v)

cust_multi = df["customer_id"].map(df["customer_id"].value_counts()) > 1
for col in ["customer_lifetime_value", "customer_churn_risk"]:
    if col in df:
        n_var = (df[cust_multi].groupby("customer_id")[col].nunique() > 1).sum()
        chk(M, f"{col} thay đổi theo dòng (có khách bị thay đổi)", True, bool(n_var > 0))

tx_c = c.groupby("customer_id").size()
tx_a = df.groupby("customer_id").size()
chk(M, "% khách có 1 giao dịch", 59.8,
    {"Completed": pct((tx_c == 1).sum(), len(tx_c)), "mọi dòng": pct((tx_a == 1).sum(), len(tx_a))}, 1)
chk(M, "% khách có 2 – 8 giao dịch", 40.2,
    {"Completed": pct((tx_c >= 2).sum(), len(tx_c)), "mọi dòng": pct((tx_a >= 2).sum(), len(tx_a))}, 1)
chk(M, "Số giao dịch tối đa của 1 khách", 8, {"Completed": tx_c.max(), "mọi dòng": tx_a.max()})
chk(M, "TB giao dịch mỗi cửa hàng", 570, {"Completed": N_C / 200, "mọi dòng": N_ALL / 200})
chk(M, "TB giao dịch mỗi cửa hàng – tháng (khoảng)", 24, {"Completed": N_C / 4800, "mọi dòng": N_ALL / 4800})
chk(M, "TB giao dịch mỗi sản phẩm", 24, {"mọi dòng": N_ALL / 5000, "Completed": N_C / 5000})
rep = c.groupby("customer_id").agg(n=("transaction_id", "size"), s=("store_id", "nunique"))
rep = rep[rep["n"] >= 2]
chk(M, "% khách mua lặp lại mua ở ≥ 2 cửa hàng", 99.6, pct((rep["s"] >= 2).sum(), len(rep)), 1)

sub_cat = df.groupby("product_subcategory")["product_category"].nunique()
chk(M, "Danh mục con trùng tên ở ≥ 2 danh mục", "Cereal,Lotion,Shampoo,Sparkling Water",
    ",".join(sorted(sub_cat[sub_cat > 1].index)))
chk(M, "Category → Department: số danh mục vi phạm", 0,
    int((df.groupby("product_category")["product_department"].nunique() > 1).sum()))
city_reg = stores.groupby("store_city")["store_region"].nunique()
chk(M, "Số thành phố có cửa hàng ở cả 5 khu vực", 5, int((city_reg == 5).sum()))

b = df.groupby("basket_id").agg(s=("store_id", "nunique"), cu=("customer_id", "nunique"),
                                d=("transaction_date", "nunique"))
chk(M, "Số basket_id", 45500, len(b))
chk(M, "Số giỏ chứa giao dịch của nhiều cửa hàng", 34523, int((b["s"] > 1).sum()))
chk(M, "Số giỏ khác cửa hàng hoặc khác khách hoặc khác ngày", 34583, int(((b > 1).any(axis=1)).sum()))
e = df.groupby("employee_id").agg(r=("employee_role", "nunique"), s=("store_id", "nunique"))
chk(M, "Số employee_id", 500, len(e))
chk(M, "Số mã nhân viên có role/store thay đổi", 500, int(((e > 1).any(axis=1)).sum()))
p = df.groupby("promotion_id")["promotion_type"].nunique()
chk(M, "Số promotion_id", 500, len(p))
chk(M, "Số mã khuyến mãi có promotion_type thay đổi", 500, int((p > 1).sum()))
cp = df.groupby("campaign_id")["marketing_channel"].nunique()
chk(M, "Số campaign_id", 100, len(cp))
chk(M, "Số mã chiến dịch có marketing_channel thay đổi", 100, int((cp > 1).sum()))

# ===========================================================================
# MỤC 3.5 – DATA PROFILING & KIỂM TRA CÔNG THỨC
# ===========================================================================
M = "3.5"
chk(M, "quantity min – max", (1, 175), (df["quantity"].min(), df["quantity"].max()))
chk(M, "quantity_sold min – max", (1, 40), (df["quantity_sold"].min(), df["quantity_sold"].max()))
chk(M, "gross_profit nhỏ nhất", -156.24, df["gross_profit"].min(), 2)
chk(M, "Số dòng gross_profit âm (mọi trạng thái)", 7651, int((df["gross_profit"] < 0).sum()))
chk(M, "% dòng gross_profit âm (mọi trạng thái)", 6.38, pct((df["gross_profit"] < 0).sum(), N_ALL), 2)
chk(M, "shopping_hour → shopping_period: số giờ vi phạm", 0,
    int((df.groupby("shopping_hour")["shopping_period"].nunique() > 1).sum()))
hol = df.groupby("transaction_date")[["is_holiday", "holiday_name"]].nunique(dropna=False)
chk(M, "transaction_date → is_holiday, holiday_name: số ngày vi phạm (cờ lễ gán ngẫu nhiên)", 730,
    int((hol > 1).any(axis=1).sum()))
chk(M, "% dòng is_holiday = Yes (khoảng)", 8, pct(yes("is_holiday").sum(), N_ALL))
hy = df[yes("is_holiday")].groupby("transaction_date").size()
chk(M, "Số dòng 'Yes' mỗi ngày min – max", (3, 24), (hy.min(), hy.max()))
chk(M, "discount_percent cố định theo sản phẩm (số SP vi phạm)", 0,
    int((df.groupby("product_id")["discount_percent"].nunique() > 1).sum()))
chk(M, "overstock_status = Yes (số dòng)", 8, int(yes("overstock_status").sum()))
chk(M, "stockout_status chỉ có giá trị", "No", ",".join(df["stockout_status"].astype(str).unique()))
for col in ["store_size_sqft", "customer_income", "country"]:
    chk(M, f"{col} chỉ có 1 giá trị", 1, df[col].nunique())

TOL = 0.01
chk(M, "net_sales = gross_sales − discount_amount (dòng sai)", 0,
    int(((df["gross_sales"] - df["discount_amount"] - df["net_sales"]).abs() > TOL).sum()))
chk(M, "total_amount = net_sales + tax_amount (dòng sai)", 0,
    int(((df["net_sales"] + df["tax_amount"] - df["total_amount"]).abs() > TOL).sum()))
chk(M, "cost_of_goods_sold = quantity_sold × unit_cost (dòng sai)", 0,
    int(((df["quantity_sold"] * df["unit_cost"] - df["cost_of_goods_sold"]).abs() > TOL).sum()))
chk(M, "quantity ≠ quantity_sold (dòng)", 1200, int(bad.sum()))
chk(M, "gross_profit = net_sales − COGS (dòng sai)", 1200,
    int(((df["net_sales"] - df["cost_of_goods_sold"] - df["gross_profit"]).abs() > TOL).sum()))
chk(M, "gross_profit = sales_revenue − COGS (dòng sai)", 0,
    int(((df["sales_revenue"] - df["cost_of_goods_sold"] - df["gross_profit"]).abs() > TOL).sum()))
chk(M, "Dòng lỗi trùng đúng 1.200 dòng quantity lỗi", True,
    bool(((((df["net_sales"] - df["cost_of_goods_sold"] - df["gross_profit"]).abs() > TOL)) == bad).all()))
cust = c.groupby("customer_id").agg(clv=("customer_lifetime_value", "mean"), spend=("net_sales", "sum"))
chk(M, "Tương quan CLV với chi tiêu thực của khách", -0.003,
    {"theo khách, Completed": cust["clv"].corr(cust["spend"]),
     "theo dòng": df["customer_lifetime_value"].corr(df["net_sales"])}, 3)

monthly = c.groupby("ym")["net_sales"].sum()
chk(M, "Doanh thu tháng min – max", (373153, 415388), (monthly.min(), monthly.max()))
chk(M, "Hệ số biến thiên doanh thu tháng %", 2.8, monthly.std(ddof=0) / monthly.mean() * 100, 1)
st_rev = c.groupby("store_id").agg(ns=("net_sales", "sum"), gp=("gross_profit", "sum"))
st_rev["m"] = st_rev["gp"] / st_rev["ns"] * 100
chk(M, "Doanh thu cửa hàng (2 năm) min – max", (38644, 54084), (st_rev["ns"].min(), st_rev["ns"].max()))
chk(M, "Biên LN cửa hàng min – max %", (35.3, 40.5), (st_rev["m"].min(), st_rev["m"].max()), 1)
md = by(c, "discount_percent", margin)
chk(M, "Biên LN ở mức chiết khấu 0% / 50%", (46.10, -6.45), (md[0], md[50]), 2)
mc = by(c, "product_category", margin)
chk(M, "Biên LN danh mục thấp nhất", "Kidswear", mc.idxmin())
chk(M, "Biên LN danh mục cao nhất", "Supplements", mc.idxmax())
chk(M, "Biên LN danh mục min – max %", (28.87, 44.45), (mc.min(), mc.max()), 2)
chk(M, "Số giao dịch mỗi khách min – max", (1, 8), (tx_c.min(), tx_c.max()))
chk(M, "Số giao dịch TB mỗi khách", 1.55, tx_c.mean(), 2)

# ===========================================================================
# MỤC 3.6 – ĐÁNH GIÁ CHẤT LƯỢNG + MỤC 3.7 (R01 – R14) + BR
# ===========================================================================
M = "3.6"
single = tx_a[tx_a == 1].index
rp = df[df["customer_id"].isin(single)]
chk(M, "Khách chỉ 1 giao dịch nhưng repeat_purchase = Yes", 26143,
    {"mọi dòng": int(rp.loc[rp["repeat_purchase"] == "Yes", "customer_id"].nunique()),
     "Completed": int(c[c["customer_id"].isin(tx_c[tx_c == 1].index) & c["repeat_purchase"].eq("Yes")]
                      ["customer_id"].nunique())})
chk(M, "refund_amount > 0 khi không trả hàng (dòng)", 1799,
    int(((df["refund_amount"] > 0) & ~yes("return_flag")).sum()))
chk(M, "% dòng expired_product = Yes", 39.1, pct(yes("expired_product").sum(), N_ALL), 1)
chk(M, "Doanh thu nếu KHÔNG sửa lỗi (mọi trạng thái)", 10454215.92, df["net_sales"].sum(), 2)
chk(M, "Doanh thu sau R05 (mọi trạng thái)", 9995644.58, f["net_sales"].sum(), 2)
chk(M, "Chênh lệch do 1.200 dòng lỗi %", 4.6, pct(df["net_sales"].sum() - f["net_sales"].sum(),
                                                   f["net_sales"].sum()), 1)
chk(M, "Doanh thu Completed", 9482650.06, c["net_sales"].sum(), 2)
chk(M, "Doanh thu thêm nếu tính cả Pending/Failed (khoảng)", 513000,
    round(f["net_sales"].sum() - c["net_sales"].sum(), -3))

M = "3.7"
chk(M, "R01 – khóa rỗng (dòng)", 0,
    int(df[["transaction_id", "customer_id", "store_id", "product_id"]].isna().any(axis=1).sum()))
chk(M, "R02 – transaction_id trùng (dòng)", 0, int(df["transaction_id"].duplicated().sum()))
chk(M, "R03 – ngày ngoài 2023 – 2024 (dòng)", 0,
    int((~df["transaction_date"].between("2023-01-01", "2024-12-31")).sum()))
chk(M, "R04 – quantity_sold ≤ 0 (dòng)", 0, int((df["quantity_sold"] <= 0).sum()))
chk(M, "R05 – quantity ≠ quantity_sold (dòng)", 1200, int(bad.sum()))
r06 = (((f["gross_sales"] - f["discount_amount"] - f["net_sales"]).abs() > 0.02) |
       ((f["net_sales"] - f["cost_of_goods_sold"] - f["gross_profit"]).abs() > 0.02))
chk(M, "R06 – sau R05 còn lệch công thức (dòng)", 0, int(r06.sum()))
chk(M, "R07 – số dòng đổi chiết khấu sang 0 – 1", 120000, N_ALL)
chk(M, "R08 – số danh mục con phải đổi tên", 4, int((sub_cat > 1).sum()))
chk(M, "R10 – customer_education thiếu (dòng)", 8291, int(df["customer_education"].isna().sum()))
chk(M, "R10 – customer_occupation thiếu (dòng)", 3649, int(df["customer_occupation"].isna().sum()))
chk(M, "R10 – customer_membership_status thiếu (dòng)", 12088,
    int(df["customer_membership_status"].isna().sum()))
chk(M, "R12 – số dòng is_completed = 1", 113931, int((df["payment_status"] == "Completed").sum()))

M = "2.6 BR"
chk(M, "BR01 – % giao dịch chưa thanh toán thành công", 5.06, pct(N_ALL - N_C, N_ALL), 2)
chk(M, "BR02 – total_amount = net_sales + tax ở % dòng", 100.0,
    pct(((df["net_sales"] + df["tax_amount"] - df["total_amount"]).abs() <= TOL).sum(), N_ALL), 1)
ratio = (df.loc[bad, "quantity"] / df.loc[bad, "quantity_sold"])
chk(M, "BR05 – quantity bị phóng đại (lần) min – max", (3, 7), (ratio.min(), ratio.max()))
lr = by(c, "discount_percent", lambda g: pct((g["gross_profit"] < 0).sum(), len(g)))
chk(M, "BR08 – tỷ lệ lỗ ở mức 20% ≤ 10% và 25% > 10%", True, bool(lr[20] <= 10 and lr[25] > 10))
chk(M, "BR09 – số giao dịch lỗ (Completed)", 7276, int((c["gross_profit"] < 0).sum()))
chk(M, "BR09 – % giao dịch lỗ (Completed)", 6.39, pct((c["gross_profit"] < 0).sum(), N_C), 2)
pg = c.groupby("product_id").agg(gp=("gross_profit", "sum"), ns=("net_sales", "sum"))
loss_p = pg[pg["gp"] < 0]
chk(M, "BR10 – số sản phẩm lỗ (2 năm)", 318, len(loss_p))
chk(M, "BR12 – ngày cuối của dữ liệu", "2024-12-30", str(c["transaction_date"].max().date()))
sm = c.pivot_table(index="store_id", columns="ym", values="net_sales", aggfunc="sum", fill_value=0)
ratio_sm = sm.div(sm.mean(axis=1), axis=0)
red, yel_incl = int((ratio_sm < 0.5).sum().sum()), int((ratio_sm < 0.7).sum().sum())
chk(M, "BR14 – số cửa hàng – tháng", 4800, sm.size)
chk(M, "BR14 – mức Đỏ (< 50%)", 146, red)
chk(M, "BR14 – mức Vàng (< 70%)", 817, {"< 70% (gồm cả Đỏ)": yel_incl, "50% – 70%": yel_incl - red})
chk(M, "BR16 – coupon_value > doanh thu (dòng)", 1185,
    {"mọi dòng, gốc": int((df["coupon_value"] > df["net_sales"]).sum()),
     "mọi dòng, đã sửa": int((f["coupon_value"] > f["net_sales"]).sum()),
     "Completed": int((c["coupon_value"] > c["net_sales"]).sum())})

# ===========================================================================
# MỤC 3.9 – KẾT QUẢ KHẢO SÁT THỬ CỦA 31 CÂU HỎI (nền: Completed, sau R05)
# ===========================================================================
M = "3.9"
chk(M, "S1 – Doanh thu", 9482650.06, c["net_sales"].sum(), 2)
chk(M, "S1 – Lợi nhuận gộp", 3574128.31, c["gross_profit"].sum(), 2)
chk(M, "S1 – Biên lợi nhuận %", 37.69, margin(c), 2)
chk(M, "S1 – Số đơn", 113931, N_C)
yr = c.groupby("year")["net_sales"].sum()
chk(M, "S1 – Doanh thu 2023", 4745360, yr[2023])
chk(M, "S1 – Doanh thu 2024", 4737290, yr[2024])
chk(M, "S2 – YoY 2024 %", -0.17, pct(yr[2024] - yr[2023], yr[2023]), 2)
ym = c.groupby(["year", "month"])["net_sales"].sum().unstack(0)
yoy_m = (ym[2024] / ym[2023] - 1) * 100
mom = c.groupby("ym")["net_sales"].sum().pct_change().dropna() * 100
chk(M, "S2 – tháng thấp nhất / cao nhất (tháng)", (7, 6),
    {"YoY theo tháng 2024": (int(yoy_m.idxmin()), int(yoy_m.idxmax())),
     "MoM": (mom.idxmin().month, mom.idxmax().month)})
chk(M, "S2 – mức thấp nhất / cao nhất %", (-6.16, 4.35),
    {"YoY theo tháng 2024": (yoy_m.min(), yoy_m.max()), "MoM": (mom.min(), mom.max())}, 2)
reg = c.groupby("store_region")["net_sales"].sum()
chk(M, "S3 – East chiếm % doanh thu", 25.1, pct(reg["East"], reg.sum()), 1)
dep = c.groupby("product_department")["net_sales"].sum()
for name, v in {"Food": 38.9, "Beverages": 10.9, "Household": 10.0}.items():
    chk(M, f"S4 – {name} chiếm % doanh thu", v, pct(dep.get(name, 0), dep.sum()), 1)
chk(M, "S5 – cuối tuần chiếm % số đơn", 28.6, pct(c["is_weekend"].eq("Yes").sum(), N_C), 1)
# Ngày lễ theo lịch Mỹ (DIM_DATE tự sinh, mục 5.5.2) – không dùng cờ lễ của nguồn
US_HOLIDAYS = pd.to_datetime([
    "2023-01-01", "2024-01-01",  # New Year
    "2023-02-14", "2024-02-14",  # Valentines Day
    "2023-04-09", "2024-03-31",  # Easter
    "2023-05-29", "2024-05-27",  # Memorial Day (thứ Hai cuối tháng 5)
    "2023-07-04", "2024-07-04",  # Independence Day
    "2023-09-04", "2024-09-02",  # Labor Day (thứ Hai đầu tháng 9)
    "2023-10-31", "2024-10-31",  # Halloween
    "2023-11-23", "2024-11-28",  # Thanksgiving (thứ Năm thứ 4 của tháng 11)
    "2023-12-25", "2024-12-25",  # Christmas
])
cal_h = c["transaction_date"].isin(US_HOLIDAYS)
chk(M, "S5 – số ngày lễ theo lịch Mỹ trong 2 năm", 18, len(US_HOLIDAYS))
chk(M, "S5 – AOV ngày lễ (theo lịch) / ngày thường", (83.15, 83.23), (aov(c[cal_h]), aov(c[~cal_h])), 2)
chk(M, "S6 – AOV toàn chuỗi", 83.23, aov(c), 2)
chk(M, "S6 – đơn vị mỗi đơn", 8.5, c["quantity"].mean(), 1)

prod = c.groupby("product_id")["net_sales"].sum().sort_values(ascending=False)
chk(M, "P1 – 20% sản phẩm top chiếm % doanh thu", 50.6, pct(prod.iloc[:len(prod) // 5].sum(), prod.sum()), 1)
chk(M, "P2 – số sản phẩm xếp hạng được", 5000, c["product_id"].nunique())
chk(M, "P3 – số sản phẩm lỗ", 318, len(loss_p))
chk(M, "P3 – doanh thu của SP lỗ", 320942, loss_p["ns"].sum())
chk(M, "P3 – số tiền lỗ", 56553,
    {"tổng gross_profit của SP lỗ": -loss_p["gp"].sum(),
     "tổng các giao dịch lỗ": -c.loc[c["gross_profit"] < 0, "gross_profit"].sum()})
mdp = by(c, "product_department", margin)
chk(M, "P4 – ngành hàng biên thấp nhất / cao nhất", "Baby Products / Stationery",
    f"{mdp.idxmin()} / {mdp.idxmax()}")
chk(M, "P4 – biên ngành hàng min – max %", (34.93, 40.11), (mdp.min(), mdp.max()), 2)
mb = by(c, "brand_type", margin)
chk(M, "P4 – biên Premium / Store Brand %", (36.50, 38.26), (mb["Premium"], mb["Store Brand"]), 2)
chk(M, "P5 – biên ở mức 0/20/30/40/50 %", (46.10, 30.30, 24.10, 8.29, -6.45),
    tuple(md[x] for x in [0, 20, 30, 40, 50]), 2)
chk(M, "P6 – chênh giá đối thủ cố định theo SP (số SP vi phạm)", 0,
    int((df.groupby("product_id")["price_difference_from_competitor"].nunique() > 1).sum()))

chk(M, "O1 – cửa hàng – tháng mức Đỏ / Vàng", (146, 817),
    {"Vàng = < 70%": (red, yel_incl), "Vàng = 50–70%": (red, yel_incl - red)})
chk(M, "O2 – số giao dịch lỗ", 7276, int((c["gross_profit"] < 0).sum()))
chk(M, "O2 – tổng tiền lỗ", 56553, -c.loc[c["gross_profit"] < 0, "gross_profit"].sum())
chk(M, "O2 – giao dịch lỗ khi chiết khấu < 20%", 0,
    int(((c["gross_profit"] < 0) & (c["discount_percent"] < 20)).sum()))
chk(M, "O2 – tỷ lệ lỗ ở mức 50%", 57.8, lr[50], 1)
hi = c[c["discount_percent"] >= 30]
chk(M, "O3 – SP chiết khấu ≥ 30% chiếm % doanh thu", 11.02, pct(hi["net_sales"].sum(), c["net_sales"].sum()), 2)
chk(M, "O3 – lợi nhuận từ SP chiết khấu ≥ 30%", 112647, hi["gross_profit"].sum())
chk(M, "O4 – tỷ lệ trả hàng %", 3.06,
    {"Completed": pct(c["return_flag"].eq("Yes").sum(), N_C), "mọi dòng": pct(yes("return_flag").sum(), N_ALL)}, 2)
chk(M, "O4 – tỷ lệ khiếu nại %", 2.97,
    {"Completed": pct(c["complaint_flag"].eq("Yes").sum(), N_C), "mọi dòng": pct(yes("complaint_flag").sum(), N_ALL)}, 2)
chk(M, "O4 – thời gian chờ TB (phút)", 5.23,
    {"Completed": c["checkout_wait_time_minutes"].mean(), "mọi dòng": df["checkout_wait_time_minutes"].mean()}, 2)
w_c = c.groupby("store_id")["checkout_wait_time_minutes"].mean()
w_a = df.groupby("store_id")["checkout_wait_time_minutes"].mean()
chk(M, "O4 – thời gian chờ theo cửa hàng min – max", (4.85, 5.61),
    {"Completed": (w_c.min(), w_c.max()), "mọi dòng": (w_a.min(), w_a.max())}, 2)
chk(M, "O5 – % Failed + Pending", 5.06, pct(N_ALL - N_C, N_ALL), 2)
chk(M, "O5 – % Failed", 2.03, pct(ps["Failed"], N_ALL), 2)
pair = df.groupby(["store_id", "product_id"]).size()
chk(M, "O6 – overstock Yes (dòng)", 8, int(yes("overstock_status").sum()))
chk(M, "O6 – % cặp cửa hàng – SP chỉ có 1 dòng", 94.2, pct((pair == 1).sum(), len(pair)), 1)
chk(M, "O6 – % dòng ghi hết hạn", 39.1, pct(yes("expired_product").sum(), N_ALL), 1)
chk(M, "O7 – số cửa hàng – tháng", 4800, sm.size)

cs = c.groupby("customer_id").agg(n=("transaction_id", "size"), m=("net_sales", "sum"),
                                  last=("transaction_date", "max"))
chk(M, "C1 – số khách có giao dịch Completed", 73561, len(cs))
for col, name, rng in [("customer_segment", "phân khúc", (82.27, 83.90)),
                       ("age_group", "nhóm tuổi", (82.36, 83.92))]:
    a_ = by(c, col, aov)
    chk(M, f"C1 – AOV theo {name} min – max", rng, (a_.min(), a_.max()), 2)
chk(M, "C2 – số khách mua ≥ 2 lần", 29547, int((cs["n"] >= 2).sum()))
chk(M, "C2 – % khách mua ≥ 2 lần", 40.2, pct((cs["n"] >= 2).sum(), len(cs)), 1)
chk(M, "C2 – số đơn TB mỗi khách", 1.55, cs["n"].mean(), 2)
cc = c.sort_values("transaction_date")
gaps = cc.groupby("customer_id")["transaction_date"].diff().dt.days.dropna()
gap_mean = cc.groupby("customer_id")["transaction_date"].apply(
    lambda s: s.diff().dt.days.mean()).dropna()
chk(M, "C2 – trung vị khoảng cách 2 lần mua (ngày)", 192,
    {"TB mỗi khách": gap_mean.median(), "mọi khoảng cách": gaps.median()})
y23 = set(c.loc[c["year"] == 2023, "customer_id"])
y24 = set(c.loc[c["year"] == 2024, "customer_id"])
chk(M, "C3 – khách mua cả 2023 và 2024", 17192, len(y23 & y24))
t24 = c[c["year"] == 2024]
chk(M, "C3 – % giao dịch 2024 của khách đã mua 2023", 37.8, pct(t24["customer_id"].isin(y23).sum(), len(t24)), 1)
top = cs["m"].sort_values(ascending=False)
chk(M, "C4 – 10% khách chi tiêu cao nhất chiếm % doanh thu", 35.0,
    {"top floor(10%)": pct(top.iloc[:len(top) // 10].sum(), top.sum()),
     "top ceil(10%)": pct(top.iloc[:math.ceil(len(top) / 10)].sum(), top.sum())}, 1)
rec = (pd.Timestamp("2024-12-31") - cs["last"]).dt.days
chk(M, "C4 – Recency trung vị (ngày)", 283, rec.median())
chk(M, "C4 – Monetary trung vị (USD)", 85.0, cs["m"].median(), 1)
per_c = c["shopping_period"].value_counts(normalize=True) * 100
chk(M, "C5 – buổi sáng chiếm % số đơn", 58.1, per_c["Morning"], 1)
chk(M, "C5 – Late Night chiếm % số đơn", 1.5, per_c["Late Night"], 1)
ch_o = c["sales_channel"].value_counts(normalize=True) * 100
ch_r = c.groupby("sales_channel")["net_sales"].sum() / c["net_sales"].sum() * 100
chk(M, "C6 – In Store / Mobile App / Website %", (59.7, 15.1, 10.2),
    {"số đơn": tuple(ch_o[x] for x in ["In Store", "Mobile App", "Website"]),
     "doanh thu": tuple(ch_r[x] for x in ["In Store", "Mobile App", "Website"])}, 1)
pm = c["payment_method"].value_counts(normalize=True) * 100
chk(M, "C6 – Credit Card / Cash %", (30.2, 19.8), (pm.get("Credit Card", 0), pm.get("Cash", 0)), 1)
ms = c["shopping_mission"].value_counts(normalize=True) * 100
chk(M, "C7 – Weekly Stock-Up / Routine Grocery / Quick Purchase %", (25.2, 24.9, 15.0),
    tuple(ms[x] for x in ["Weekly Stock-Up", "Routine Grocery", "Quick Purchase"]), 1)
am = by(c, "shopping_mission", aov)
chk(M, "C7 – mục đích có AOV cao nhất", "Promotional Shopping", am.idxmax())
chk(M, "C7 – AOV cao nhất", 84.61, am.max(), 2)
promo = c["promotion_active"].eq("Yes")
chk(M, "C8 – % giao dịch có khuyến mãi", 35.2, pct(promo.sum(), N_C), 1)
chk(M, "C8 – % giao dịch dùng coupon", 14.0, pct(c["coupon_used"].eq("Yes").sum(), N_C), 1)
chk(M, "C8 – AOV có / không khuyến mãi", (83.42, 83.13), (aov(c[promo]), aov(c[~promo])), 2)
chk(M, "C8 – biên LN có / không khuyến mãi %", (37.61, 37.73), (margin(c[promo]), margin(c[~promo])), 2)
mem = c["loyalty_program_member"].eq("Yes")
chk(M, "C9 – hội viên chiếm % số đơn", 70.0, pct(mem.sum(), N_C), 1)
chk(M, "C9 – AOV hội viên / không hội viên", (83.2, 83.2), (aov(c[mem]), aov(c[~mem])), 1)
rc = c[c["customer_id"].isin(cs[cs["n"] >= 2].index)].groupby("customer_id")["product_department"].nunique()
chk(M, "C10 – % khách mua lặp lại mua ≥ 2 ngành hàng", 83.5, pct((rc >= 2).sum(), len(rc)), 1)
chk(M, "C11 – số kênh marketing / mức phản hồi", (8, 4),
    (c["marketing_channel"].nunique(), c["campaign_response"].nunique()))

# ===========================================================================
# MỤC 2.7, 2.8 – AI VÀ GIỚI HẠN; MỤC 5.5 – SỐ DÒNG CÁC BẢNG CHIỀU
# ===========================================================================
M = "2.7 / 2.8"
chk(M, "AI-1 – số dòng đầu vào (cửa hàng × tháng)", 4800, sm.size)
chk(M, "AI-2 – số khách đầu vào", 73561, len(cs))
aovs, mars = [], []
for col in ["customer_segment", "customer_gender", "age_group", "membership_tier"]:
    aovs += list(by(c, col, aov))
    mars += list(by(c, col, margin))
chk(M, "AOV theo thuộc tính khách min – max", (81.73, 83.92), (min(aovs), max(aovs)), 2)
chk(M, "Biên LN theo thuộc tính khách min – max %", (37.1, 38.1), (min(mars), max(mars)), 1)

M = "5.5"
chk(M, "DIM_DATE – số ngày 01/01/2023 – 31/12/2024", 731,
    len(pd.date_range("2023-01-01", "2024-12-31")))
wk = df.groupby("transaction_date")["week_number"].first()
chk(M, "DIM_DATE – week_number là tuần ISO (% ngày khớp)", 100.0,
    pct((wk.values == wk.index.isocalendar().week.values).sum(), len(wk)), 1)
chk(M, "DIM_DATE – tuần của 01/01/2023 / 30/12/2024", (52, 1),
    (int(wk[pd.Timestamp("2023-01-01")]), int(wk[pd.Timestamp("2024-12-30")])))

# DIM_CUSTOMER: khách bị trống ở một số dòng nhưng có giá trị ở dòng khác (mục 5.5.3)
for col, mixed_doc, all_doc in [("customer_education", 1497, 4539), ("customer_occupation", 2251, 1341)]:
    g = df.groupby("customer_id")[col]
    has_na = g.apply(lambda s: s.isna().any())
    has_v = g.apply(lambda s: s.notna().any())
    chk(M, f"DIM_CUSTOMER – {col}: số khách trống ở một số dòng", mixed_doc, int((has_na & has_v).sum()))
    chk(M, f"DIM_CUSTOMER – {col}: số khách trống ở mọi dòng → Unknown", all_doc, int((has_na & ~has_v).sum()))

# DIM_PRODUCT: price_gap_band (mục 5.5.5)
gap = df.drop_duplicates("product_id")["price_difference_from_competitor"]
chk(M, "price_gap_band ±1: Rẻ hơn / Tương đương / Đắt hơn (số SP)", (654, 3675, 671),
    ((gap < -1).sum(), gap.between(-1, 1).sum(), (gap > 1).sum()))
chk(M, "Ngưỡng ±5 cũ: số SP rơi vào 'Tương đương'", 4956, int(gap.between(-5, 5).sum()))
chk(M, "Khoảng chênh giá phân vị 10% – 90%", (-1.27, 1.27), tuple(gap.quantile([0.1, 0.9])), 2)
chk(M, "DIM_TIME – số giờ", 24, df["shopping_hour"].nunique())
chk(M, "DIM_CHANNEL – số dòng", 5, df["sales_channel"].nunique())
chk(M, "DIM_PAYMENT – số tổ hợp (≤ 18)", 18, len(df.groupby(["payment_method", "payment_status"])))
n_promo = len(df.groupby(["promotion_type", "coupon_used"]))
chk(M, f"DIM_PROMOTION – số tổ hợp ≤ 16 (thực tế {n_promo})", True, n_promo <= 16)
chk(M, "DIM_MARKETING – số tổ hợp (≤ 32)", 32, len(df.groupby(["marketing_channel", "campaign_response"])))
chk(M, "DIM_SHOPPING_MISSION – số dòng", 7, df["shopping_mission"].nunique())

# ---------------------------------------------------------------------------
# Xuất kết quả
# ---------------------------------------------------------------------------
res = pd.DataFrame(rows)
n_ok = (res["kq"] == "✅").sum()
n_base = (res["kq"] == "✅*").sum()
n_bad = (res["kq"] == "❌").sum()

lines = [
    "# Kết quả kiểm chứng số liệu trong Data Modeling Doc",
    "",
    f"Nguồn: `{CSV.name}` ({N_ALL:,} dòng × {df.shape[1]} cột). "
    "Tạo bởi `scripts/01_kiem_chung_doc.py`.",
    "",
    f"**Tổng: {len(res)} con số** – ✅ khớp: **{n_ok}** · "
    f"✅* khớp nhưng doc cần ghi rõ nền tính: **{n_base}** · ❌ lệch: **{n_bad}**",
    "",
    "Nền mặc định của mục 3.9: giao dịch Completed, sau khi sửa 1.200 dòng lỗi (R05, BR01).",
    "",
]
if n_bad:
    lines += ["## ❌ Các con số lệch", "", "| Mục | Nội dung | Doc ghi | Tính ra | Ghi chú |",
              "|---|---|---|---|---|"]
    for r in res[res["kq"] == "❌"].itertuples():
        lines.append(f"| {r.muc} | {r.noi_dung} | {r.doc} | {r.tinh_ra} | {r.ghi_chu} |")
    lines.append("")
if n_base:
    lines += ["## ✅* Khớp nhưng nên ghi rõ nền tính trong doc", "",
              "| Mục | Nội dung | Doc ghi | Tính ra | Ghi chú |", "|---|---|---|---|---|"]
    for r in res[res["kq"] == "✅*"].itertuples():
        lines.append(f"| {r.muc} | {r.noi_dung} | {r.doc} | {r.tinh_ra} | {r.ghi_chu} |")
    lines.append("")
lines += ["## Toàn bộ kết quả", ""]
for muc, g in res.groupby("muc", sort=False):
    lines += [f"### Mục {muc}", "", "| | Nội dung | Doc ghi | Tính ra | Ghi chú |", "|---|---|---|---|---|"]
    for r in g.itertuples():
        lines.append(f"| {r.kq} | {r.noi_dung} | {r.doc} | {r.tinh_ra} | {r.ghi_chu} |")
    lines.append("")
OUT.write_text("\n".join(lines), encoding="utf-8")

print(f"\nTổng {len(res)} con số: ✅ {n_ok} | ✅* {n_base} | ❌ {n_bad}")
for r in res[res["kq"] != "✅"].itertuples():
    print(f"  {r.kq} [{r.muc}] {r.noi_dung}: doc {r.doc} | tính {r.tinh_ra} | {r.ghi_chu}")
print(f"\nChi tiết: {OUT}")

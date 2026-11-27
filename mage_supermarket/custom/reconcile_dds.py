"""
BLOCK 4 – DF14 reconcile_dds: đối soát DDS theo doc mục 5.10, mỗi phép kiểm tra -> 1 sự kiện RECONCILE.
Số mong đợi lấy từ doc (kết quả khảo sát mục 3.9) và từ chính Stage / sales_clean.
"""
from mage_supermarket.utils import etl_metadata as meta
from mage_supermarket.utils.stage_helpers import connect

if 'custom' not in globals():
    from mage_ai.data_preparation.decorators import custom
if 'test' not in globals():
    from mage_ai.data_preparation.decorators import test

DF_RECONCILE = 14
TOL = 0.01

# (tên kiểm tra, câu SQL trả về giá trị thực, giá trị mong đợi – số hoặc câu SQL)
CHECKS = [
    ('Số dòng FACT_SALES = số dòng Stage − số dòng bị loại',
     'SELECT COUNT(*) FROM dbo.FACT_SALES',
     """SELECT (SELECT COUNT(*) FROM Supermarket_Stage.dbo.stg_sales)
             - (SELECT COUNT(DISTINCT transaction_id) FROM Supermarket_Stage.dbo.stg_reject
                WHERE etl_run_id = (SELECT MAX(etl_run_id) FROM Supermarket_Stage.dbo.sales_clean))"""),
    ('transaction_id không trùng trong FACT_SALES',
     'SELECT COUNT(*) - COUNT(DISTINCT transaction_id) FROM dbo.FACT_SALES', 0),
    ('SUM(net_sales) Completed (doc 5.10)',
     'SELECT SUM(net_sales) FROM dbo.FACT_SALES WHERE is_completed = 1', 9482650.06),
    ('SUM(gross_profit) Completed (doc 5.10)',
     'SELECT SUM(gross_profit) FROM dbo.FACT_SALES WHERE is_completed = 1', 3574128.31),
    ('Số đơn Completed (doc 5.10)',
     'SELECT SUM(CAST(is_completed AS INT)) FROM dbo.FACT_SALES', 113931),
    ('SUM(net_sales) FACT = sales_clean',
     'SELECT SUM(net_sales) FROM dbo.FACT_SALES',
     'SELECT SUM(net_sales) FROM Supermarket_Stage.dbo.sales_clean'),
    ('Công thức net_sales = gross_sales − discount_amount (dòng lệch > 0,02)',
     'SELECT COUNT(*) FROM dbo.FACT_SALES WHERE ABS(gross_sales - discount_amount - net_sales) > 0.02', 0),
    ('Công thức gross_profit = net_sales − COGS (dòng lệch > 0,02)',
     'SELECT COUNT(*) FROM dbo.FACT_SALES WHERE ABS(net_sales - cost_of_goods_sold - gross_profit) > 0.02', 0),
    ('Khóa ngoại mồ côi trong FACT_SALES',
     """SELECT COUNT(*) FROM dbo.FACT_SALES f
        WHERE NOT EXISTS (SELECT 1 FROM dbo.DIM_DATE d WHERE d.date_key = f.date_key)
           OR NOT EXISTS (SELECT 1 FROM dbo.DIM_CUSTOMER c WHERE c.customer_key = f.customer_key)
           OR NOT EXISTS (SELECT 1 FROM dbo.DIM_STORE s WHERE s.store_key = f.store_key)
           OR NOT EXISTS (SELECT 1 FROM dbo.DIM_PRODUCT p WHERE p.product_key = f.product_key)""", 0),
    ('Giao dịch dùng khóa Unknown (−1)',
     """SELECT COUNT(*) FROM dbo.FACT_SALES WHERE -1 IN (date_key, time_key, customer_key, store_key, product_key,
        channel_key, payment_key, promotion_key, marketing_key, mission_key)""", 0),
    ('Mỗi khách đúng một phiên bản hiện hành',
     'SELECT COUNT(*) FROM (SELECT customer_id FROM dbo.DIM_CUSTOMER GROUP BY customer_id HAVING SUM(is_current) <> 1) x', 0),
    ('Mỗi sản phẩm đúng một phiên bản hiện hành',
     'SELECT COUNT(*) FROM (SELECT product_id FROM dbo.DIM_PRODUCT GROUP BY product_id HAVING SUM(is_current) <> 1) x', 0),
    ('DIM_DATE đủ 731 ngày', 'SELECT COUNT(*) FROM dbo.DIM_DATE WHERE date_key > 0', 731),
    ('% Completed (doc 5.10)',
     'SELECT ROUND(100.0 * SUM(CAST(is_completed AS INT)) / COUNT(*), 2) FROM dbo.FACT_SALES', 94.94),
]


@custom
def reconcile(ctx: dict, *args, **kwargs) -> dict:
    run_id = ctx['run_id']
    try:
        meta.flow_start(run_id, DF_RECONCILE, ctx['cet'])
        passed, failed = 0, []
        with connect('SQL_DB_DDS') as conn:
            cur = conn.cursor()
            for name, sql_actual, expected in CHECKS:
                actual = cur.execute(sql_actual).fetchone()[0]
                if isinstance(expected, str):
                    expected = cur.execute(expected).fetchone()[0]
                ok = actual is not None and abs(float(actual) - float(expected)) <= TOL
                meta.log_event(run_id, meta.RECONCILE, meta.SUCCESS if ok else meta.FAILED,
                               data_flow_id=DF_RECONCILE, rows=None,
                               message=f'{name}: mong đợi {expected}, thực tế {actual} – {"khớp" if ok else "LỆCH"}')
                print(f'  {"✅" if ok else "❌"} {name}: mong đợi {expected}, thực tế {actual}')
                if ok:
                    passed += 1
                else:
                    failed.append(name)

        meta.flow_end(run_id, DF_RECONCILE, not failed, rows=len(CHECKS),
                      message=f'{passed}/{len(CHECKS)} kiểm tra khớp' + (f'; lệch: {failed}' if failed else ''))
        if failed:
            raise RuntimeError(f'Đối soát lệch: {failed}')
        return {**ctx, 'reconcile_passed': passed, 'reconcile_total': len(CHECKS)}

    except Exception as e:
        meta.fail_run(run_id, e)
        raise


@test
def test_output(output, *args) -> None:
    assert output['reconcile_passed'] == output['reconcile_total']

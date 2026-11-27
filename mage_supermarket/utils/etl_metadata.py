"""
Ghi metadata ETL & kiểm toán vào schema meta của Supermarket_DDS (doc mục 6).

Trình tự trong một lần chạy package (doc mục 6.6):
    run_id, cet = start_run(package_id)            # etl_run_log (Running) + RUN_START; CET = giờ bắt đầu
    lset = flow_start(run_id, data_flow_id, cet)    # data_flow Running + FLOW_START
    ...  chạy data flow ...
    log_event(run_id, DQ_FIX, ..., rule_id='R05', rows=1200)
    flow_end(run_id, data_flow_id, ok=True, rows=...)   # FLOW_END, Success, LSET = CET
    end_run(run_id, ok=True, rows_read=..., ...)        # cập nhật etl_run_log + RUN_END
"""
from mage_supermarket.utils.stage_helpers import connect

# meta.event_type
RUN_START, RUN_END, FLOW_START, FLOW_END = 1, 2, 3, 4
DQ_REJECT, DQ_FIX, DQ_TEST, RECONCILE, ERROR, MANUAL_CHANGE = 5, 6, 7, 8, 9, 10
# meta.status
NOT_RUN, SUCCESS, FAILED, RUNNING, WARNING = 0, 1, 2, 3, 4


def query(sql, *params, database='SQL_DB_DDS'):
    """Chạy câu SELECT, trả về dòng đầu tiên."""
    with connect(database) as conn:
        return conn.cursor().execute(sql, *params).fetchone()


def _exec(sql, *params, fetch=False):
    with connect('SQL_DB_DDS') as conn:
        cur = conn.cursor()
        cur.execute(sql, *params)
        row = cur.fetchone() if fetch else None
        conn.commit()
    return row


def log_event(run_id, event_type_id, status_id, data_flow_id=None, rule_id=None, rows=None, message=None,
              event_time=None):
    """event_time = None -> giờ hiện tại của SQL Server."""
    _exec("""INSERT INTO meta.event_log (run_id, event_type_id, data_flow_id, rule_id, rows_affected,
                                         status_id, message, event_time)
             VALUES (?, ?, ?, ?, ?, ?, ?, COALESCE(?, SYSDATETIME()))""",
          run_id, event_type_id, data_flow_id, rule_id, rows, status_id, (message or '')[:4000] or None, event_time)


def start_run(package_id, source_file=None, rows_read=None):
    """Tạo 1 dòng etl_run_log (Running). Trả về (run_id, CET)."""
    run_id, cet = _exec("""INSERT INTO meta.etl_run_log (package_id, start_time, source_file, rows_read, status_id)
                           OUTPUT INSERTED.run_id, INSERTED.start_time
                           VALUES (?, SYSDATETIME(), ?, ?, ?)""",
                        package_id, source_file, rows_read, RUNNING, fetch=True)
    log_event(run_id, RUN_START, RUNNING, message=f'Bắt đầu package {package_id}')
    return int(run_id), cet


def flow_start(run_id, data_flow_id, cet, event_time=None):
    """Đặt data flow = Running, ghi CET, ghi FLOW_START. Trả về LSET hiện tại."""
    lset, = _exec("""UPDATE meta.data_flow SET status_id = ?, CET = ?
                     OUTPUT INSERTED.LSET WHERE data_flow_id = ?""",
                  RUNNING, cet, data_flow_id, fetch=True)
    log_event(run_id, FLOW_START, RUNNING, data_flow_id=data_flow_id,
              message=f'LSET = {lset}, CET = {cet}', event_time=event_time)
    return lset


def flow_end(run_id, data_flow_id, ok, rows=None, message=None, warning=False, event_time=None):
    """Thành công: FLOW_END, LSET = CET. Lỗi: ERROR, LSET giữ nguyên."""
    status = (WARNING if warning else SUCCESS) if ok else FAILED
    _exec(f"""UPDATE meta.data_flow
              SET status_id = ?, last_run_id = ? {', LSET = CET' if ok else ''}
              WHERE data_flow_id = ?""", status, run_id, data_flow_id)
    log_event(run_id, FLOW_END if ok else ERROR, status, data_flow_id=data_flow_id, rows=rows, message=message,
              event_time=event_time)


def end_run(run_id, ok, rows_read=None, rows_loaded=None, rows_rejected=None, rows_fixed=None,
            message=None, warning=False):
    status = (WARNING if warning else SUCCESS) if ok else FAILED
    _exec("""UPDATE meta.etl_run_log
             SET end_time = SYSDATETIME(), rows_read = COALESCE(?, rows_read), rows_loaded = ?,
                 rows_rejected = ?, rows_fixed = ?, status_id = ?, message = ?
             WHERE run_id = ?""",
          rows_read, rows_loaded, rows_rejected, rows_fixed, status, (message or '')[:4000] or None, run_id)
    log_event(run_id, RUN_END, status, message=message or ('Success' if ok else 'Failed'))


def fail_run(run_id, exc, data_flow_id=None):
    """Dùng trong except của mỗi block: ghi ERROR, đóng lần chạy với trạng thái Failed."""
    msg = f'{type(exc).__name__}: {exc}'
    if data_flow_id is not None:
        flow_end(run_id, data_flow_id, False, message=msg)
    end_run(run_id, False, message=msg)

{# Dùng đúng tên schema khai báo (dbo, snap), không ghép thêm tiền tố như mặc định của dbt #}
{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- if custom_schema_name is none -%}{{ target.schema }}{%- else -%}{{ custom_schema_name | trim }}{%- endif -%}
{%- endmacro %}


{#
  Khóa đại diện ổn định qua các lần chạy (doc mục 5.7 – key management):
    - dòng đã có trong bảng chiều: giữ nguyên khóa cũ
    - dòng mới: khóa = khóa lớn nhất hiện có + ROW_NUMBER
    - thành viên Unknown: khóa = -1
  Dùng trong model incremental, với CTE "src" (dữ liệu nguồn), "e" (dòng hiện có), "mx" (khóa lớn nhất).
#}
{% macro existing_rows(key_col, nk_cols) %}
    {#- bỏ cột khóa tự nhiên trùng tên với cột khóa (vd DIM_TIME: time_key vừa là khóa vừa là NK) -#}
    {%- set nks = nk_cols | reject('equalto', key_col) | list -%}
    {% if is_incremental() %}
        select {{ key_col }}, etl_run_id{% for c in nks %}, {{ c }}{% endfor %} from {{ this }}
    {% else %}
        select cast(null as int) as {{ key_col }}, cast(null as int) as etl_run_id
        {% for c in nks %}, cast(null as nvarchar(200)) as {{ c }}{% endfor %}
        where 1 = 0
    {% endif %}
{% endmacro %}

{% macro max_key(key_col) %}
    {% if is_incremental() %}
        select coalesce(max({{ key_col }}), 0) as max_key from {{ this }} where {{ key_col }} > 0
    {% else %}
        select 0 as max_key
    {% endif %}
{% endmacro %}

{% macro surrogate_key(key_col, unknown_cond, order_by) %}
    case
        when {{ unknown_cond }} then -1
        when e.{{ key_col }} is not null then e.{{ key_col }}
        else mx.max_key + row_number() over (
                 partition by case when e.{{ key_col }} is null and not ({{ unknown_cond }}) then 1 else 0 end
                 order by {{ order_by }})
    end
{% endmacro %}

{% macro join_existing(nk_cols) %}
    left join e on {% for c in nk_cols %}{% if not loop.first %} and {% endif %}e.{{ c }} = src.{{ c }}{% endfor %}
{% endmacro %}

{# Cột kiểm toán của bảng chiều (doc mục 6.5.4) #}
{% macro dim_audit_columns() %}
    cast(coalesce(e.etl_run_id, {{ var('etl_run_id') }}) as int) as etl_run_id,
    cast({{ var('etl_run_id') }} as int)                        as updated_run_id,
    cast(sysdatetime() as datetime2(0))                         as load_date
{% endmacro %}

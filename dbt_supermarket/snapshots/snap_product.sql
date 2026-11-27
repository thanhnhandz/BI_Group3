{#
  SCD loại 2 cho sản phẩm (doc mục 5.7): theo dõi lịch sử giá vốn, giá niêm yết, chiết khấu, trạng thái.
#}
{% snapshot snap_product %}
{{
    config(
        unique_key='product_id',
        strategy='check',
        check_cols=['unit_cost', 'regular_price', 'discount_percent', 'product_status']
    )
}}
select * from {{ ref('product_current') }}
{% endsnapshot %}

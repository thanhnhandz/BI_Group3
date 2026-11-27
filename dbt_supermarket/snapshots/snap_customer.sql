{#
  SCD loại 2 cho khách hàng (doc mục 5.7): khi phân khúc hoặc trạng thái hội viên đổi,
  dbt đóng phiên bản cũ (dbt_valid_to) và thêm phiên bản mới.
#}
{% snapshot snap_customer %}
{{
    config(
        unique_key='customer_id',
        strategy='check',
        check_cols=['customer_segment', 'membership_tier', 'customer_membership_status', 'loyalty_program_member']
    )
}}
select * from {{ ref('customer_current') }}
{% endsnapshot %}

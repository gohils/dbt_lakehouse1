{% snapshot customer_snapshot %}

{{
config(
    target_schema='gold_history',
    unique_key='customer_id',
    strategy='check',
    check_cols=[
        'customer_name',
        'city',
        'state',
        'country',
        'segment',
        '_record_hash'
    ]
)
}}

select
    customer_id,
    customer_name,
    city,
    state,
    country,
    segment,
    source_updated_time,
    _record_hash,
    _source_system,
    _batch_id

from {{ ref('stg_customer') }}

{% endsnapshot %}
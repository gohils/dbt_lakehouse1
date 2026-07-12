{{ config(
    materialized='table'
) }}


select


{{ generate_surrogate_key([
    'customer_id',
    'dbt_valid_from'
]) }}
as customer_sk,


customer_id,

customer_name,

city,

state,

country,

segment,


cast(dbt_valid_from as timestamp)
as effective_start_date,


coalesce(
    cast(dbt_valid_to as timestamp),
    {{ future_timestamp() }}
)
as effective_end_date,


case
    when dbt_valid_to is null
    then 1
    else 0
end as current_flag,


source_updated_time,

_record_hash,


{{ current_ts() }}
as processed_time


from {{ ref('customer_snapshot') }}
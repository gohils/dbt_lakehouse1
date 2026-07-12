{{ config(
    materialized='incremental',
    unique_key='order_id',
    incremental_strategy='merge'
) }}


select

order_id,

customer_id,

product_id,


cast(order_date as date)
as order_date,


quantity,

amount,


source_updated_time,


'DBT_SEED'
as _source_system,


current_timestamp()
as _ingestion_time,


'BATCH_001'
as _batch_id,


{{ generate_hash([
    'order_id',
    'customer_id',
    'product_id',
    'order_date',
    'quantity',
    'amount'
]) }}
as _record_hash,


current_timestamp()
as processed_time


from {{ref('sales_orders')}}
{{ config(
    materialized='incremental',
    unique_key='customer_id',
    incremental_strategy='merge'
) }}

select

customer_id,

customer_name,

city,

state,

country,

segment,

source_updated_time,


'DBT_SEED' as _source_system,


'customers.csv' as _source_file_name,


{{ current_ts() }} as _ingestion_time,


{{ string_literal(var('batch_id','BATCH_UNKNOWN')) }}
as _batch_id,


{{ generate_hash([
    'customer_id',
    'customer_name',
    'city',
    'state',
    'country',
    'segment'
]) }}
as _record_hash,


{{ current_ts() }} as processed_time


from {{ ref('customers') }}


{% if is_incremental() %}


where source_updated_time >=

(

select

{{ subtract_hours(
    "coalesce(max(source_updated_time)," ~ min_timestamp() ~ ")",
    1
) }}

from {{ this }}

)


{% endif %}
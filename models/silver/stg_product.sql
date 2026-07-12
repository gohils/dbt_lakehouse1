{{ config(
    materialized='incremental',
    unique_key='product_id',
    incremental_strategy='merge'
) }}

select

product_id,

product_name,

category,

price,

source_updated_time,


'DBT_SEED'
as _source_system,


'products.csv'
as _source_file_name,


{{ current_ts() }}
as _ingestion_time,


'{{ var("batch_id","BATCH_UNKNOWN") }}'
as _batch_id,


{{ generate_hash([
    'product_id',
    'product_name',
    'category',
    'price'
]) }}
as _record_hash,


{{ current_ts() }}
as processed_time


from {{ ref('products') }}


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
select

product_id,

product_name,

category,

price,

_record_hash,

processed_time


from {{ref('stg_product')}}
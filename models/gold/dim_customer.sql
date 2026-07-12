select


customer_id,

customer_name,

city,

state,

country,

segment,


_record_hash,

processed_time


from {{ref('stg_customer')}}
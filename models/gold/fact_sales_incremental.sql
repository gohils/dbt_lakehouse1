{{ config(

materialized='incremental',

unique_key='order_id',

incremental_strategy='merge'

)}}



select


s.order_id,


s.order_date,


c.customer_id,

c.customer_name,


p.product_id,

p.product_name,


s.quantity,

s.amount,


s._record_hash,


current_timestamp()
as processed_time



from {{ref('stg_sales_order')}} s


join {{ref('dim_customer')}} c

on s.customer_id=c.customer_id


join {{ref('dim_product')}} p

on s.product_id=p.product_id
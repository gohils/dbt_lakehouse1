# dbt Medallion Architecture

For a **demo **, using `dbt seed` as the Bronze ingestion layer is perfectly fine. In production, Bronze ingestion is normally done by **Auto Loader, Kafka, Fivetran, ADF, Airflow, etc.**, but for demonstrating **dbt Medallion Architecture**, `dbt seed → Silver → Gold` is a very common approach.

The demo architecture becomes:

```text
                CSV Files
                   |
                   |
               dbt seed
                   |
                   v

        Unity Catalog Bronze Layer
        sales_dev.bronze
        -----------------
        customers
        products
        sales_orders

                   |
                   |
              dbt models
                   |
                   v

        Silver Layer
        sales_dev.silver
        -----------------
        dim_customer_clean
        dim_product_clean
        fact_sales_clean

                   |
                   |
              dbt models
                   |
                   v

        Gold Layer
        sales_dev.gold
        -----------------
        dim_customer
        dim_product
        fact_sales
```

---

# 1. Project Structure

```text
zdbt_lakehouse_demo

├── dbt_project.yml
│
├── seeds
│   |
│   ├── customers.csv
│   ├── products.csv
│   └── sales_orders.csv
│
├── models
│
│   ├── silver
│   │   |
│   │   ├── stg_customer.sql
│   │   ├── stg_product.sql
│   │   └── stg_sales_order.sql
│   │
│   └── gold
│       |
│       ├── dim_customer.sql
│       ├── dim_product.sql
│       └── fact_sales.sql
│
├── snapshots
│   |
│   └── customer_snapshot.sql
│
└── models/schema.yml
```

---

# 2. Databricks Profile

`profiles.yml`

```yaml
zdatabricks1:

  target: dev

  outputs:

    dev:

      type: databricks

      host: dbc-xxxx.cloud.databricks.com

      http_path: /sql/1.0/warehouses/xxxx

      token: xxxxx


      catalog: sales_dev

      schema: bronze

      threads: 8
```

---

# 3. dbt_project.yml

```yaml
name: zdbt_lakehouse_demo

version: 1.0.0

config-version: 2


profile: zdatabricks1



seeds:

  zdbt_lakehouse_demo:

    +catalog: sales_dev

    +schema: bronze

    +quote_columns: false



models:


  zdbt_lakehouse_demo:


    silver:

      +catalog: sales_dev

      +schema: silver

      +materialized: incremental



    gold:

      +catalog: sales_dev

      +schema: gold

      +materialized: table



snapshots:

  zdbt_lakehouse_demo:

    +catalog: sales_dev

    +schema: gold_history
```

---

# 4. Bronze Layer using dbt seed

## seeds/customers.csv

```csv
customer_id,customer_name,city,state,country,segment
1,John Doe,New York,NY,USA,A
2,Jane Smith,Los Angeles,CA,USA,B
3,Michael Johnson,San Francisco,CA,USA,A
4,Emily Brown,Chicago,IL,USA,C
```

---

## seeds/products.csv

```csv
product_id,product_name,category,price
1,Laptop,Electronics,1200
2,Phone,Electronics,800
3,Desk,Furniture,300
```

---

## seeds/sales_orders.csv

```csv
order_id,customer_id,product_id,order_date,quantity,amount
101,1,1,2024-03-01,2,2400
102,2,2,2024-03-02,1,800
103,3,3,2024-03-03,2,600
```

Run:

```bash
dbt seed
```

Creates:

```text
sales_dev.bronze.customers

sales_dev.bronze.products

sales_dev.bronze.sales_orders
```

---

# 5. Silver Customer Transformation

`models/silver/stg_customer.sql`

```sql
{{ config(

materialized='incremental',

unique_key='customer_id'

)}}


select

customer_id,

customer_name,

city,

state,

country,

segment,

current_timestamp()
as processed_time


from {{ref('customers')}}


{% if is_incremental() %}

where customer_id not in

(
select customer_id
from {{this}}
)

{% endif %}
```

Creates:

```text
sales_dev.silver.stg_customer
```

---

# 6. Silver Product

`stg_product.sql`

```sql
{{ config(

materialized='incremental',

unique_key='product_id'

)}}


select

product_id,

product_name,

category,

price,

current_timestamp()
processed_time


from {{ref('products')}}


{% if is_incremental() %}

where product_id not in

(
select product_id
from {{this}}
)

{% endif %}
```

---

# 7. Silver Sales

`stg_sales_order.sql`

```sql
{{ config(

materialized='incremental',

unique_key='order_id'

)}}


select

order_id,

customer_id,

product_id,

cast(order_date as date)
order_date,

quantity,

amount,

current_timestamp()
processed_time


from {{ref('sales_orders')}}


{% if is_incremental() %}

where order_id not in

(
select order_id
from {{this}}
)

{% endif %}
```

---

# 8. Gold Dimension Customer

`models/gold/dim_customer.sql`

```sql
select

customer_id,

customer_name,

city,

state,

country,

segment


from {{ref('stg_customer')}}
```

Creates:

```text
sales_dev.gold.dim_customer
```

---

# 9. Gold Dimension Product

```sql
select

product_id,

product_name,

category,

price


from {{ref('stg_product')}}
```

---

# 10. Gold Fact Sales

`fact_sales.sql`

```sql
select


s.order_id,

s.order_date,


c.customer_id,

c.customer_name,


p.product_id,

p.product_name,


s.quantity,

s.amount


from {{ref('stg_sales_order')}} s


join {{ref('dim_customer')}} c

on s.customer_id=c.customer_id


join {{ref('dim_product')}} p

on s.product_id=p.product_id
```

Creates:

```text
sales_dev.gold.fact_sales
```

---

# 11. Add Data Quality Tests

`models/schema.yml`

```yaml
version: 2


models:

- name: dim_customer

  columns:

  - name: customer_id

    tests:

    - unique

    - not_null



- name: fact_sales

  columns:

  - name: order_id

    tests:

    - unique

    - not_null
```

Run:

```bash
dbt test
```

---

# 12. Demo Incremental Load

Add new rows:

`seeds/customers.csv`

```csv
5,Alice Green,Seattle,WA,USA,A
6,Bob White,Miami,FL,USA,B
```

Run:

```bash
dbt seed --full-refresh
```

Then:

```bash
dbt run
```

The Silver incremental models process new records.

---

# 13. Final Demo Execution Flow

```bash
# Bronze ingestion
dbt seed


# Silver transformation
dbt run --select silver


# Gold marts
dbt run --select gold


# Quality validation
dbt test


# Documentation
dbt docs generate
```

---

This demo now covers the main enterprise dbt + Databricks Lakehouse concepts:

✅ Unity Catalog
✅ Bronze/Silver/Gold layers
✅ dbt seed ingestion
✅ Incremental models
✅ Delta tables
✅ Star schema
✅ Data quality tests
✅ Documentation
✅ SCD2-ready snapshots

The only major production difference is replacing `dbt seed` with **Auto Loader / CDC ingestion** while keeping the Silver and Gold dbt layers almost identical.

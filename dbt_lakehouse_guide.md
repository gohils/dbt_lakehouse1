
---

# dbt + Databricks Unity Catalog

# Medallion Architecture Implementation Guide

## 1. Overview
dbt + Databricks Unity Catalog Medallion Architecture implementation guide
* Architecture overview
* Project structure
* Databricks configuration
* Bronze/Silver/Gold layers
* dbt seed ingestion pattern
* Incremental MERGE models
* Audit columns
* SCD Type 2 implementation
* Fact incremental processing
* Data quality tests
* Execution commands
* Production migration considerations

This guide demonstrates an enterprise-style **Databricks Lakehouse implementation using dbt** following the Medallion Architecture pattern:

```text
                 Source Systems
                      |
                      |
              (ADF / Auto Loader /
               Kafka / Fivetran)
                      |
                      |
                      v

              Bronze Layer
              Raw Ingestion
              Delta Tables

                      |
                      |
                      v

              Silver Layer
              Cleansed /
              Conformed Data

                      |
                      |
                      v

              Gold Layer
              Business Data Model

                      |
                      |
              BI / Analytics / ML
```

For this demo:

* `dbt seed` simulates Bronze ingestion.
* dbt models implement Silver and Gold transformations.
* Databricks Delta Lake provides storage.
* Unity Catalog manages governance.

---

# 2. Target Architecture

Databricks Catalog:

```
sales_dev
|
+-- bronze
|
+-- silver
|
+-- gold
|
+-- gold_history
```

---

## Bronze

Purpose:

* Store raw source data
* Preserve ingestion history
* Enable replay
* Support troubleshooting

Tables:

```
sales_dev.bronze

customers

products

sales_orders
```

---

## Silver

Purpose:

* Data cleansing
* Standardization
* Deduplication
* Business rules
* Incremental MERGE

Tables:

```
sales_dev.silver

stg_customer

stg_product

stg_sales_order
```

---

## Gold

Purpose:

* Reporting model
* Star schema
* Business consumption

Tables:

```
sales_dev.gold


dim_customer

dim_customer_scd2

dim_product

fact_sales

fact_sales_incremental
```

---

## Gold History

Purpose:

* Historical dimensions

```
sales_dev.gold_history

customer_snapshot
```

---

# 3. dbt Project Structure

```
zdbt_lakehouse_demo

|
├── dbt_project.yml
|
├── seeds
│
│   ├── customers.csv
│   ├── products.csv
│   └── sales_orders.csv
|
├── models
│
│   ├── silver
│   │
│   │── stg_customer.sql
│   │── stg_product.sql
│   │── stg_sales_order.sql
│   │
│   └── gold
│
│      ├── dim_customer.sql
│      ├── dim_customer_scd2.sql
│      ├── dim_product.sql
│      ├── fact_sales.sql
│      └── fact_sales_incremental.sql
|
├── snapshots
│
│   └── customer_snapshot.sql
|
└── models/schema.yml
```

---

# 4. Databricks dbt Profile

`profiles.yml`

Location:

```
~/.dbt/profiles.yml
```

Example:

```yaml
zdatabricks1:

  target: dev

  outputs:

    dev:

      type: databricks

      host: dbc-xxxx.cloud.databricks.com

      http_path: /sql/1.0/warehouses/xxxx

      token: xxxx

      catalog: sales_dev

      schema: bronze

      threads: 8
```

---

# 5. dbt Project Configuration

`dbt_project.yml`

```yaml
name: zdbt_lakehouse_demo

version: 1.0.0

config-version: 2


profile: zdatabricks1


seeds:

  zdbt_lakehouse_demo:

    +catalog: sales_dev

    +schema: bronze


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

# 6. Bronze Layer

## Purpose

Bronze keeps:

* raw data
* ingestion metadata
* lineage information

Production ingestion:

```
Auto Loader
Kafka
ADF
Fivetran
CDC
```

Demo ingestion:

```
dbt seed
```

---

Example:

`customers.csv`

```csv
customer_id,
customer_name,
city,
state,
country,
segment,
source_updated_time
```

---

After:

```bash
dbt seed
```

Creates:

```
sales_dev.bronze.customers
```

---

# 7. Audit Columns Pattern

Enterprise lakehouses normally maintain technical metadata.

---

## Bronze Columns

```
Business columns

customer_id
customer_name
city


Technical columns

_source_system

_source_file_name

_ingestion_time

_batch_id

_record_hash
```

---

## Silver Columns

```
Business columns

customer_id
customer_name


Technical columns

source_updated_time

processed_time

_batch_id

_record_hash
```

---

## Gold Columns

Expose mainly:

```
Business attributes

Measures

Dates
```

Optional:

```
processed_time
```

---

# 8. Silver Incremental Pattern

Example:

`stg_customer.sql`

```sql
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


'DBT_SEED'
as _source_system,


current_timestamp()
as _ingestion_time,


'BATCH_001'
as _batch_id,


sha2(
concat_ws('|',
customer_id,
customer_name,
city,
state,
country,
segment
),
256
)
as _record_hash,


current_timestamp()
as processed_time


from {{ref('customers')}}
```

---

This supports:

* New records
* Changed records
* Delta MERGE

---

# 9. Gold Dimension

`dim_customer.sql`

```sql
select

customer_id,

customer_name,

city,

state,

country,

segment,

processed_time

from {{ref('stg_customer')}}
```

---

# 10. Gold Fact Table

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

s.amount,


current_timestamp()
as processed_time


from {{ref('stg_sales_order')}} s


join {{ref('dim_customer')}} c

on s.customer_id=c.customer_id


join {{ref('dim_product')}} p

on s.product_id=p.product_id
```

---

# 11. Fact Incremental Pattern

For large transaction tables:

```sql
{{ config(

materialized='incremental',

unique_key='order_id',

incremental_strategy='merge'

)}}


select *

from {{ref('stg_sales_order')}}
```

Supports:

```
New orders
Changed orders
Late arriving updates
```

---

# 12. SCD Type 2 Pattern

## Snapshot

`snapshots/customer_snapshot.sql`

```sql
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
],

invalidate_hard_deletes=true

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

from {{ref('stg_customer')}}

{% endsnapshot %}
```

---

# 13. SCD2 Dimension

`dim_customer_scd2.sql`

```sql
{{ config(
materialized='table'
) }}

select


sha2(
concat(
customer_id,
cast(dbt_valid_from as string)
),
256
)
as customer_sk,


customer_id,

customer_name,

city,

state,

country,

segment,


dbt_valid_from
as effective_start_date,


coalesce(
dbt_valid_to,
timestamp('9999-12-31 23:59:59')
)
as effective_end_date,


case
when dbt_valid_to is null
then 1
else 0
end
as current_flag,


source_updated_time,

_record_hash,


current_timestamp()
as processed_time


from {{ref('customer_snapshot')}}
```

---

Result:

| customer_id | city      | current_flag |
| ----------- | --------- | ------------ |
| 100         | Sydney    | 0            |
| 100         | Melbourne | 1            |

---

# 14. Data Quality Testing

`schema.yml`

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

---

Run:

```bash
dbt test
```

---

# 15. Complete Pipeline Execution

## Initial Load

```bash
dbt seed --full-refresh

dbt build
```

---

## Daily Production Run

```bash
dbt build
```

Execution:

```
Bronze
 |
 |
Silver Incremental MERGE
 |
 |
Snapshot SCD2
 |
 |
Gold Dimensions
 |
 |
Gold Facts
 |
 |
Data Quality Tests
```

---

# 16. Production Difference

Demo:

```
dbt seed
   |
   v
Bronze
```

Production:

```
Source Systems

      |

Auto Loader / CDC / Kafka

      |

Bronze Delta Tables

      |

dbt build

      |

Silver / Gold
```

---

# 17. Enterprise Capabilities Covered

This pattern demonstrates:

✅ Databricks Unity Catalog
✅ Delta Lake
✅ Medallion Architecture
✅ dbt models
✅ dbt incremental MERGE
✅ SCD Type 2 dimensions
✅ Audit columns
✅ Record hash change detection
✅ Data quality testing
✅ Star schema modelling
✅ Production-style orchestration

This is a representative **enterprise Databricks + dbt Lakehouse pattern** used for migrating traditional ETL/data warehouse workloads into modern cloud platforms.

{#
===========================================================
dbt Medallion Architecture Utility Macros

Supported adapters:
- Databricks Delta Lake
- BigQuery

Purpose:
Centralize SQL portability logic

Used by:
- Silver incremental MERGE models
- SCD Type 2 dimensions
- Record hash detection
- Audit columns
===========================================================
#}


{#
-----------------------------------------------------------
Current Timestamp
-----------------------------------------------------------
#}

{% macro current_ts() %}

{{ dbt.current_timestamp() }}

{% endmacro %}



{#
-----------------------------------------------------------
Generate Record Hash

Purpose:
- Incremental change detection
- SCD2 tracking
- MERGE comparison

Returns:
Same hash format across platforms

-----------------------------------------------------------
#}

{% macro generate_hash(columns) %}


{% if target.type == 'databricks' %}


sha2(
    concat_ws(
        '|',
        {% for column in columns %}
            coalesce(cast({{ column }} as string),'')
            {% if not loop.last %},{% endif %}
        {% endfor %}
    ),
    256
)


{% elif target.type == 'bigquery' %}


to_hex(
    md5(
        concat(
            {% for column in columns %}
                coalesce(cast({{ column }} as string),'')
                {% if not loop.last %},'|',{% endif %}
            {% endfor %}
        )
    )
)


{% else %}

{{ exceptions.raise_compiler_error(
"generate_hash not supported for adapter: " ~ target.type
) }}

{% endif %}


{% endmacro %}




{#
-----------------------------------------------------------
Generate Surrogate Key

Used for:
- Dimension surrogate keys
- SCD2 keys

-----------------------------------------------------------
#}

{% macro generate_surrogate_key(columns) %}

{{ generate_hash(columns) }}

{% endmacro %}




{#
-----------------------------------------------------------
Default Minimum Date

Used for first incremental load

Important:
Matches source column datatype

-----------------------------------------------------------
#}

{% macro min_timestamp() %}


{% if target.type == 'databricks' %}


timestamp('1900-01-01 00:00:00')


{% elif target.type == 'bigquery' %}


datetime('1900-01-01 00:00:00')


{% else %}

{{ exceptions.raise_compiler_error(
"min_timestamp not supported for adapter: " ~ target.type
) }}

{% endif %}


{% endmacro %}





{#
-----------------------------------------------------------
Subtract Hours

Example:

source_updated_time >= subtract_hours(max(time),1)

-----------------------------------------------------------
#}

{% macro subtract_hours(expression, hours) %}


{% if target.type == 'databricks' %}


(
{{ expression }}
-
INTERVAL {{ hours }} HOURS
)


{% elif target.type == 'bigquery' %}


datetime_sub(
{{ expression }},
interval {{ hours }} hour
)


{% else %}


{{ exceptions.raise_compiler_error(
"subtract_hours not supported for adapter: " ~ target.type
) }}


{% endif %}


{% endmacro %}





{#
-----------------------------------------------------------
Infinite Future Date

Used for SCD2:

effective_end_date

-----------------------------------------------------------
#}
{% macro future_timestamp() %}

{% if target.type == 'databricks' %}

timestamp('9999-12-31 23:59:59')

{% elif target.type == 'bigquery' %}

timestamp('9999-12-31 23:59:59 UTC')

{% else %}

{{ exceptions.raise_compiler_error(
"future_timestamp not supported for adapter: " ~ target.type
) }}

{% endif %}

{% endmacro %}





{#
-----------------------------------------------------------
String Cast

Portable string conversion

-----------------------------------------------------------
#}

{% macro string_cast(column) %}


cast(
{{ column }}
as string
)


{% endmacro %}





{#
-----------------------------------------------------------
Batch ID Literal

Prevents:

Unrecognized name: BATCH_UNKNOWN

because:

BATCH_UNKNOWN  <-- column reference

'BATCH_UNKNOWN' <-- string literal

-----------------------------------------------------------
#}

{% macro string_literal(value) %}


'{{ value }}'


{% endmacro %}
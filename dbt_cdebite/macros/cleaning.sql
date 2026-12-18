{# Helpers that turn messy raw text into clean, typed values. #}

{# Postgres timestamps like '2026-10-01 09:44:16+00:00' -> UTC timestamp #}
{% macro utc_ts(col) -%}
    (nullif(trim({{ col }}), '')::timestamptz at time zone 'UTC')
{%- endmacro %}

{# Sheet timestamps have no timezone: treat as Europe/Lisbon, convert to UTC #}
{% macro lisbon_to_utc(col) -%}
    ((nullif(trim({{ col }}), '')::timestamp at time zone 'Europe/Lisbon') at time zone 'UTC')
{%- endmacro %}

{% macro to_num(col, precision=12, scale=2) -%}
    nullif(trim({{ col }}), '')::decimal({{ precision }}, {{ scale }})
{%- endmacro %}

{% macro to_int(col) -%}
    nullif(trim({{ col }}), '')::integer
{%- endmacro %}

{# 'welcome15 ' -> 'WELCOME15', empty -> NULL #}
{% macro clean_promo(col) -%}
    upper(nullif(trim({{ col }}), ''))
{%- endmacro %}

{# Keep only the newest copy of each key (raw may hold the same row many times) #}
{% macro latest_per_key(relation, key, order_by) -%}
    (
        select r.*, row_number() over (partition by {{ key }} order by {{ order_by }}) as _rn
        from {{ relation }} as r
    ) as deduped
{%- endmacro %}
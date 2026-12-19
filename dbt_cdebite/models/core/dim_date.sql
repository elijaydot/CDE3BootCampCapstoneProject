-- One row per calendar day that has orders
with days as (
    select distinct placed_at::date as date_day
    from {{ ref('stg_orders') }}
)
select
    date_day,
    extract(year  from date_day)::integer       as year_num,
    extract(month from date_day)::integer       as month_num,
    extract(day   from date_day)::integer       as day_of_month,
    to_char(date_day, 'Dy')                     as day_name,
    extract(dow from date_day)::integer         as day_of_week,
    (extract(dow from date_day) in (0, 6))      as is_weekend
from days

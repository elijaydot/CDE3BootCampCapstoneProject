-- Pain point 4: "Can we trust the numbers?"
-- Row counts at every layer. raw -> staging differences are duplicates we removed
-- on purpose; staging -> core must match exactly (nothing may get lost in modelling).
with counts as (
    select 'couriers' as entity,
           (select count(*) from {{ source('raw', 'couriers') }}) as raw_rows,
           (select count(*) from {{ ref('stg_couriers') }}) as staging_rows,
           (select count(*) from {{ ref('dim_couriers') }}) as core_rows
    union all
    select 'users' as entity,
           (select count(*) from {{ source('raw', 'users') }}) as raw_rows,
           (select count(*) from {{ ref('stg_users') }}) as staging_rows,
           (select count(*) from {{ ref('dim_users') }}) as core_rows
    union all
    select 'restaurants' as entity,
           (select count(*) from {{ source('raw', 'restaurants') }}) as raw_rows,
           (select count(*) from {{ ref('stg_restaurants') }}) as staging_rows,
           (select count(*) from {{ ref('dim_restaurants') }}) as core_rows
    union all
    select 'orders' as entity,
           (select count(*) from {{ source('raw', 'orders') }}) as raw_rows,
           (select count(*) from {{ ref('stg_orders') }}) as staging_rows,
           (select count(*) from {{ ref('fct_orders') }}) as core_rows
    union all
    select 'payments' as entity,
           (select count(*) from {{ source('raw', 'payments') }}) as raw_rows,
           (select count(*) from {{ ref('stg_payments') }}) as staging_rows,
           (select count(*) from {{ ref('fct_payments') }}) as core_rows
    union all
    select 'order_items' as entity,
           (select count(*) from {{ source('raw', 'order_items') }}) as raw_rows,
           (select count(*) from {{ ref('stg_order_items') }}) as staging_rows,
           (select count(*) from {{ ref('fct_order_items') }}) as core_rows
    union all
    select 'app_events' as entity,
           (select count(*) from {{ source('raw', 'app_events') }}) as raw_rows,
           (select count(*) from {{ ref('stg_app_events') }}) as staging_rows,
           (select count(*) from {{ ref('fct_app_events') }}) as core_rows
    union all
    select 'driver_gps_pings' as entity,
           (select count(*) from {{ source('raw', 'driver_gps_pings') }}) as raw_rows,
           (select count(*) from {{ ref('stg_driver_gps_pings') }}) as staging_rows,
           (select count(*) from {{ ref('fct_driver_gps_pings') }}) as core_rows
    union all
    select 'support_refunds_disputes' as entity,
           (select count(*) from {{ source('raw', 'support_refunds_disputes') }}) as raw_rows,
           (select count(*) from {{ ref('stg_support_refunds_disputes') }}) as staging_rows,
           (select count(*) from {{ ref('fct_refunds') }}) as core_rows
    union all
    select 'restaurant_commission_contracts' as entity,
           (select count(*) from {{ source('raw', 'restaurant_commission_contracts') }}) as raw_rows,
           (select count(*) from {{ ref('stg_restaurant_commission_contracts') }}) as staging_rows,
           cast(null as bigint) as core_rows
    union all
    select 'marketing_campaigns_promos' as entity,
           (select count(*) from {{ source('raw', 'marketing_campaigns_promos') }}) as raw_rows,
           (select count(*) from {{ ref('stg_marketing_campaigns_promos') }}) as staging_rows,
           cast(null as bigint) as core_rows
    union all
    select 'courier_shifts_incentives' as entity,
           (select count(*) from {{ source('raw', 'courier_shifts_incentives') }}) as raw_rows,
           (select count(*) from {{ ref('stg_courier_shifts_incentives') }}) as staging_rows,
           cast(null as bigint) as core_rows
)
select
    entity,
    raw_rows,
    staging_rows,
    raw_rows - staging_rows                                   as duplicates_removed,
    core_rows,
    case when core_rows is null then null
         else staging_rows - core_rows end                    as rows_lost_in_core,
    (core_rows is null or core_rows = staging_rows)           as core_matches_staging,
    getdate()                                                 as checked_at
from counts

-- Personal data (name, email, phone) is NOT carried into the analytics layer;
-- email_hash lets analysts count/join people without seeing who they are.
select
    u.user_id,
    md5(u.email)                    as email_hash,
    u.city,
    u.signup_at,
    u.account_status,
    o.first_order_at,
    coalesce(o.orders_placed, 0)    as orders_placed
from {{ ref('stg_users') }} as u
left join (
    select user_id, min(placed_at) as first_order_at, count(*) as orders_placed
    from {{ ref('stg_orders') }}
    group by user_id
) as o
    on o.user_id = u.user_id

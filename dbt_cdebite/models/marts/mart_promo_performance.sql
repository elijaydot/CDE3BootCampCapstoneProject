-- Pain point 3a: "Which promo codes create repeat customers, and which just give money away?"
-- Grain: one row per promo code.
with promo_orders as (
    select order_id, user_id, promo_code, placed_at, discount_amount,
           subtotal_amount, contribution_margin, is_revenue_order
    from {{ ref('fct_orders') }}
    where promo_code is not null
),
user_code as (
    select promo_code, user_id, count(*) as redemptions, min(placed_at) as first_use_at
    from promo_orders
    group by promo_code, user_id
),
came_back as (
    select
        uc.promo_code,
        uc.user_id,
        max(case when o.placed_at > uc.first_use_at then 1 else 0 end) as ordered_again
    from user_code as uc
    join {{ ref('fct_orders') }} as o on o.user_id = uc.user_id
    group by uc.promo_code, uc.user_id
),
users_agg as (
    select
        uc.promo_code,
        count(*)                                                    as distinct_users,
        sum(case when uc.redemptions > 1 then 1 else 0 end)         as repeat_code_users,
        sum(case when uc.redemptions = 1 then 1 else 0 end)         as one_time_code_users,
        sum(cb.ordered_again)                                       as users_who_ordered_again
    from user_code as uc
    join came_back as cb on cb.promo_code = uc.promo_code and cb.user_id = uc.user_id
    group by uc.promo_code
),
orders_agg as (
    select
        promo_code,
        count(*)                                                    as redemptions,
        sum(discount_amount)                                        as total_discount_given,
        round(avg(discount_amount), 2)                              as avg_discount,
        sum(subtotal_amount)                                        as total_subtotal,
        sum(case when is_revenue_order then contribution_margin else 0 end) as total_contribution_margin
    from promo_orders
    group by promo_code
)
select
    oa.promo_code,
    c.campaign_name,
    c.discount_type,
    c.discount_value,
    c.target_city,
    oa.redemptions,
    ua.distinct_users,
    ua.repeat_code_users,
    ua.one_time_code_users,
    round(ua.repeat_code_users::decimal(12,4) / nullif(ua.distinct_users, 0), 4)            as repeat_user_rate,
    ua.users_who_ordered_again,
    round(ua.users_who_ordered_again::decimal(12,4) / nullif(ua.distinct_users, 0), 4)      as came_back_rate,
    oa.total_discount_given,
    oa.avg_discount,
    oa.total_subtotal,
    oa.total_contribution_margin,
    round(oa.total_contribution_margin / nullif(oa.redemptions, 0), 2)                      as margin_per_redemption
from orders_agg as oa
join users_agg as ua on ua.promo_code = oa.promo_code
left join {{ ref('stg_marketing_campaigns_promos') }} as c on c.promo_code = oa.promo_code

select
    order_id,
    user_id,
    restaurant_id,
    courier_id,
    {{ clean_promo('promo_code') }}             as promo_code,
    lower(trim(order_status))                   as order_status,
    {{ to_num('delivery_latitude', 10, 6) }}    as delivery_latitude,
    {{ to_num('delivery_longitude', 10, 6) }}   as delivery_longitude,
    {{ to_num('subtotal_amount') }}             as subtotal_amount,
    {{ to_num('delivery_fee') }}                as delivery_fee,
    {{ to_num('discount_amount') }}             as discount_amount,
    {{ to_num('total_amount') }}                as total_amount,
    {{ utc_ts('placed_at') }}                   as placed_at,
    {{ utc_ts('preparing_at') }}                as preparing_at,
    {{ utc_ts('picked_up_at') }}                as picked_up_at,
    {{ utc_ts('delivered_at') }}                as delivered_at,
    {{ utc_ts('cancelled_at') }}                as cancelled_at,
    {{ utc_ts('updated_at') }}                  as updated_at
from {{ latest_per_key(source('raw', 'orders'), 'order_id', 'updated_at desc, _loaded_at desc') }}
where _rn = 1
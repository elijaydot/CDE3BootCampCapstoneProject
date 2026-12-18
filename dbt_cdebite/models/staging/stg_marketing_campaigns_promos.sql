select
    campaign_promo_id,
    trim(campaign_name)                         as campaign_name,
    {{ clean_promo('promo_code') }}             as promo_code,
    lower(trim(discount_type))                  as discount_type,
    {{ to_num('discount_value') }}              as discount_value,
    {{ to_num('min_order_subtotal') }}          as min_order_subtotal,
    nullif(trim(start_date), '')::date          as start_date,
    nullif(trim(end_date), '')::date            as end_date,
    trim(target_city)                           as target_city
from {{ latest_per_key(source('raw', 'marketing_campaigns_promos'), 'campaign_promo_id', '_loaded_at desc') }}
where _rn = 1
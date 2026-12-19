select
    restaurant_id,
    restaurant_name,
    cuisine_type,
    city,
    avg_prep_time_mins,
    is_active,
    latitude,
    longitude,
    created_at
from {{ ref('stg_restaurants') }}

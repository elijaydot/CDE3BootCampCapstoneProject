select
    courier_id,
    city,
    vehicle_type,
    created_at
from {{ ref('stg_couriers') }}

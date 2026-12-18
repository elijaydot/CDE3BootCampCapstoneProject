select
    contract_id,
    restaurant_id,
    trim(restaurant_name)                       as restaurant_name,
    {{ to_num('commission_pct', 5, 2) }}        as commission_pct,
    {{ to_num('commission_pct', 5, 2) }} / 100  as commission_rate,
    {{ to_num('onboarding_fee') }}              as onboarding_fee,
    nullif(trim(effective_from), '')::date      as effective_from,
    nullif(trim(effective_to), '')::date        as effective_to
from {{ latest_per_key(source('raw', 'restaurant_commission_contracts'), 'contract_id', '_loaded_at desc') }}
where _rn = 1
select
    user_id,
    trim(full_name)                 as full_name,
    lower(trim(email))              as email,
    trim(phone_number)              as phone_number,
    trim(city)                      as city,
    {{ utc_ts('signup_at') }}       as signup_at,
    lower(trim(account_status))     as account_status,
    {{ utc_ts('updated_at') }}      as updated_at
from {{ latest_per_key(source('raw', 'users'), 'user_id', 'updated_at desc, _loaded_at desc') }}
where _rn = 1
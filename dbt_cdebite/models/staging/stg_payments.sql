select
    payment_id,
    order_id,
    lower(trim(payment_method))                 as payment_method,
    lower(trim(payment_status))                 as payment_status,
    {{ to_num('amount') }}                      as amount,
    upper(trim(currency))                       as currency,
    provider_txn_ref,
    {{ to_int('attempt_number') }}              as attempt_number,
    {{ utc_ts('created_at') }}                  as created_at,
    {{ utc_ts('updated_at') }}                  as updated_at
from {{ latest_per_key(source('raw', 'payments'), 'payment_id', 'updated_at desc, _loaded_at desc') }}
where _rn = 1
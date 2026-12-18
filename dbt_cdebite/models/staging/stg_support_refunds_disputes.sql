select
    ticket_id,
    -- some ids arrive as '#ABC...' in upper case: strip '#', lower-case to match orders
    lower(replace(trim(order_id), '#', ''))     as order_id,
    lower(trim(reason))                         as reason,
    {{ to_num('refund_amount') }}               as refund_amount,
    lower(trim(status))                         as status,
    {{ lisbon_to_utc('created_at') }}           as created_at
from {{ latest_per_key(source('raw', 'support_refunds_disputes'), 'ticket_id', '_loaded_at desc') }}
where _rn = 1
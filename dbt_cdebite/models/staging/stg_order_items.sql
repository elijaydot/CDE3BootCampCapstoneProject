select
    order_item_id,
    order_id,
    trim(item_name)                             as item_name,
    trim(item_category)                         as item_category,
    {{ to_int('quantity') }}                    as quantity,
    {{ to_num('unit_price') }}                  as unit_price,
    {{ to_num('line_total') }}                  as line_total,
    {{ utc_ts('created_at') }}                  as created_at
from {{ latest_per_key(source('raw', 'order_items'), 'order_item_id', '_loaded_at desc') }}
where _rn = 1
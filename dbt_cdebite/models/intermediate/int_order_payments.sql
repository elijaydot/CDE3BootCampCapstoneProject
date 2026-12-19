-- One row per order: how many payment attempts, and did one eventually succeed?
select
    order_id,
    count(*)                                                        as payment_attempts,
    sum(case when payment_status = 'failed' then 1 else 0 end)      as failed_attempts,
    (max(case when payment_status = 'succeeded' then 1 else 0 end) = 1) as is_paid,
    coalesce(max(case when payment_status = 'succeeded' then amount end), 0) as paid_amount,
    coalesce(
        max(case when payment_status = 'succeeded' then payment_method end),
        max(payment_method)
    )                                                               as payment_method
from {{ ref('stg_payments') }}
group by order_id

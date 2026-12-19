-- One row per order that has at least one support ticket
select
    order_id,
    count(*)                                                            as refund_tickets,
    sum(case when status = 'approved' then refund_amount else 0 end)    as approved_refund_amount,
    sum(case when status = 'pending'  then refund_amount else 0 end)    as pending_refund_amount,
    min(reason)                                                         as refund_reason
from {{ ref('stg_support_refunds_disputes') }}
group by order_id

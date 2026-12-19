{{ config(severity='warn') }}
-- SOURCE-DATA CHECK (warning): shifts crossing midnight must carry a full end timestamp.
select shift_id, shift_start_utc, shift_end_utc
from {{ ref('stg_courier_shifts_incentives') }}
where shift_end_utc <= shift_start_utc

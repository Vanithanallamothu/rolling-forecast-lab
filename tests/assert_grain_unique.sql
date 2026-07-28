-- Actuals are one row per segment and month.
select segment, month_index, count(*) as n
from {{ ref('stg_actuals') }}
group by segment, month_index
having count(*) > 1

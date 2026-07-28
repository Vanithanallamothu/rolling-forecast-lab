-- stg_actuals
-- Add the 12-month lag and year-over-year growth for each segment. The lag is
-- the basis for both the seasonal-naive baseline and the driver forecast.
with a as (
    select * from {{ ref('raw_actuals') }}
)
select
    segment,
    month_index,
    month_date,
    revenue,
    lag(revenue, 12) over (partition by segment order by month_index) as revenue_ly,
    case
        when lag(revenue, 12) over (partition by segment order by month_index) is null then null
        else cast(
            revenue / lag(revenue, 12) over (partition by segment order by month_index) - 1
            as decimal(9,6))
    end as yoy_growth
from a

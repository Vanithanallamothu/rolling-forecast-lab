-- int_forecast_drivers
-- The live forecast drivers per segment: the base year-over-year growth rate and
-- its volatility, both taken from the most recent 12 months of actuals. Volatility
-- (one standard deviation of recent YoY growth) sets the width of the scenario band.
with a as (
    select * from {{ ref('stg_actuals') }}
),
horizon as (
    select max(month_index) as last_month from a
)
select
    a.segment,
    cast(avg(a.yoy_growth) as decimal(9,6))        as g_base,
    cast(coalesce(stddev_samp(a.yoy_growth), 0)
         as decimal(9,6))                          as g_volatility
from a, horizon h
where a.month_index > h.last_month - 12
group by a.segment

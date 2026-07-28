-- int_backtest
-- Rolling-origin backtest of the driver forecast against a seasonal-naive
-- baseline over the most recent backtest_horizon months.
--
-- Driver method: forecast = last-year revenue * (1 + average year-over-year
-- growth). The baseline is last-year revenue with no growth (seasonal-naive).
--
-- The average growth used by the driver method must come only from data before
-- the month being forecast. This first version averages growth over the whole
-- series, which is the mistake the fix corrects.
with s as (
    select * from {{ ref('stg_actuals') }}
    where revenue_ly is not null
),
scored as (
    select
        segment, month_index, month_date, revenue, revenue_ly,
        -- smoothed average YoY growth from a centered 7-month window
        avg(yoy_growth) over (
            partition by segment order by month_index
            rows between 3 preceding and 3 following
        ) as g_train
    from s
)
select
    segment,
    month_index,
    month_date,
    revenue                                              as actual,
    revenue_ly                                           as naive_forecast,
    cast(revenue_ly * (1 + g_train) as decimal(18,2))    as method_forecast,
    cast(abs(revenue - revenue_ly) / revenue as decimal(9,6))                       as ape_naive,
    cast(abs(revenue - revenue_ly * (1 + g_train)) / revenue as decimal(9,6))       as ape_method,
    cast((revenue_ly * (1 + g_train) - revenue) / revenue as decimal(9,6))          as pe_method
from scored
where month_index > 48 - {{ var('backtest_horizon') }}

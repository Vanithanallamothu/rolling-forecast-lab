-- mart_forecast
-- Forward revenue forecast for the next forecast_horizon months per segment, with
-- base, upside, and downside scenarios. Each future month is anchored to actual
-- revenue 12 months earlier and grown by the base rate; the scenario band is plus
-- or minus one standard deviation of recent growth. This is a live forecast, so it
-- uses all available actuals, which is legitimate (there is no future to leak).
with a as (
    select * from {{ ref('stg_actuals') }}
),
last_actual as (
    select max(month_index) as m0 from a
),
future as (
    select h as month_index
    from generate_series(
        (select m0 from last_actual) + 1,
        (select m0 from last_actual) + {{ var('forecast_horizon') }}
    ) as g(h)
),
anchored as (
    select
        a.segment,
        f.month_index,
        (date '2022-01-01' + (f.month_index - 1) * interval '1' month)::date as month_date,
        a.revenue as revenue_ly
    from future f
    join a on a.month_index = f.month_index - 12
)
select
    x.segment,
    x.month_index,
    x.month_date,
    cast(x.revenue_ly * (1 + d.g_base)                        as decimal(18,2)) as forecast_base,
    cast(x.revenue_ly * (1 + d.g_base + d.g_volatility)       as decimal(18,2)) as forecast_upside,
    cast(x.revenue_ly * (1 + d.g_base - d.g_volatility)       as decimal(18,2)) as forecast_downside
from anchored x
join {{ ref('int_forecast_drivers') }} d using (segment)
order by segment, month_index

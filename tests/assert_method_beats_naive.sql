-- The driver method must be at least as accurate as the seasonal-naive baseline
-- overall. Fails if the honest backtest ever shows the method losing to naive,
-- which would mean the forecast adds no value.
select *
from {{ ref('mart_forecast_accuracy') }}
where segment = 'ALL'
  and method_mape_pct >= naive_mape_pct

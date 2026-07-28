-- mart_forecast_accuracy
-- Aggregate the backtest into MAPE (accuracy), MPE (bias), and the improvement
-- of the driver method over the seasonal-naive baseline, per segment and total.
with b as (
    select * from {{ ref('int_backtest') }}
),
by_segment as (
    select
        segment,
        count(*)                                          as test_months,
        cast(avg(ape_naive)  * 100 as decimal(9,2))       as naive_mape_pct,
        cast(avg(ape_method) * 100 as decimal(9,2))       as method_mape_pct,
        cast(avg(pe_method)  * 100 as decimal(9,2))       as method_bias_pct
    from b
    group by segment
),
total as (
    select
        'ALL' as segment,
        count(*)                                          as test_months,
        cast(avg(ape_naive)  * 100 as decimal(9,2))       as naive_mape_pct,
        cast(avg(ape_method) * 100 as decimal(9,2))       as method_mape_pct,
        cast(avg(pe_method)  * 100 as decimal(9,2))       as method_bias_pct
    from b
)
select *,
    cast((naive_mape_pct - method_mape_pct) / nullif(naive_mape_pct, 0) * 100
         as decimal(9,2)) as mape_improvement_pct
from (select * from by_segment union all select * from total)
order by case when segment = 'ALL' then 1 else 0 end, segment

-- raw_actuals
-- Deterministic monthly revenue actuals for three segments over 48 months
-- (Jan 2022 through Dec 2025). Each series is a compounding trend times a fixed
-- monthly seasonal index times a small deterministic wiggle, so year-over-year
-- growth varies month to month (which is what makes the backtest non-trivial).
-- No random(): same inputs always produce the same series.
{{ config(materialized='table') }}

with segments as (
    select * from (values
        ('Enterprise', 500000),
        ('Mid-Market', 250000),
        ('SMB',        120000)
    ) as t(segment, base_level)
),
months as (
    select i as month_index,
           (date '2022-01-01' + (i - 1) * interval '1' month)::date as month_date
    from generate_series(1, 48) as g(i)
),
grid as (
    select s.segment, s.base_level, m.month_index, m.month_date,
           extract(month from m.month_date) as cal_month
    from segments s cross join months m
),
seasonal as (
    select *,
        case cal_month
            when 1 then 0.92 when 2 then 0.90 when 3 then 0.98 when 4 then 1.00
            when 5 then 1.02 when 6 then 1.05 when 7 then 1.03 when 8 then 0.97
            when 9 then 1.01 when 10 then 1.04 when 11 then 1.10 else 0.98
        end as seasonal_index
    from grid
)
select
    segment,
    month_index,
    month_date,
    cast(
        base_level
        * case
            when month_index <= 36
                then power(1.008, month_index)                       -- 2022-2024: steady ~10% YoY growth
            else power(1.008, 36) * power(1.004, month_index - 36)  -- 2025: growth decelerates to about +5% YoY (soft landing)
          end
        * seasonal_index                                     -- fixed seasonality
        * (1 + (((month_index * 37) % 7) - 3) / 200.0)       -- deterministic wiggle, about +/-1.5%
    as decimal(18,2)) as revenue
from seasonal

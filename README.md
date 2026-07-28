# rolling-forecast-lab

**A driver-based rolling revenue forecast on dbt and DuckDB, with base, upside, and downside scenarios and a leak-free backtest that measures accuracy honestly: 3.61 percent MAPE overall, a 42 percent improvement over a seasonal-naive baseline that ranges from 68 percent on the stable segment to 13 percent on the volatile one.**

![ci](https://github.com/Vanithanallamothu/rolling-forecast-lab/actions/workflows/ci.yml/badge.svg)
![dbt tests](https://img.shields.io/badge/dbt%20tests-13%2F13%20passing-brightgreen)
![backtest](https://img.shields.io/badge/backtest%20MAPE-3.61%25%20leak--free-blue)
![stack](https://img.shields.io/badge/stack-dbt%20%2B%20DuckDB-yellow)
![license](https://img.shields.io/badge/license-MIT-green)

## What this solves

- **A forecast with no accuracy number is just an opinion.** Every forecast here carries a backtested MAPE measured on held-out months, so the accuracy claim is earned, not asserted.
- **Backtests lie when they peek at the future.** The training window for every driver is strictly prior to the month being forecast, and the repo shows exactly how a common leakage bug flattered the result before it was fixed.
- **One number hides the risk.** The forward forecast ships as base, upside, and downside scenarios, with the band set by recent growth volatility rather than a guess.

## Executive summary

Finance teams are asked how confident they are in a forecast, and too often the honest answer is that no one has measured it. This project builds a transparent, driver-based rolling forecast and, just as importantly, backtests it against a seasonal-naive baseline so the accuracy is a number rather than a feeling. The method is deliberately simple enough for a finance partner to challenge: each month is forecast as the same month last year grown by the recent year-over-year growth rate.

The dataset is 48 months of revenue across three segments, with steady growth through 2024 and a deliberate deceleration in 2025 so the backtest has a real regime change to cope with. A rolling-origin backtest over the most recent 12 months compares the driver method to the naive baseline. The honest overall result is a method MAPE of 3.61 percent against the naive 6.24 percent, a 42 percent improvement, with a small positive bias of 2.12 percent. The improvement is uneven by design: the stable Enterprise segment gains 68 percent over naive, while the volatile SMB segment gains only 13 percent, which is a direct signal about where to trust the forecast and where to widen the band.

The forward forecast projects the next 12 months per segment with a base case and a plus or minus one standard deviation scenario band. For the demo that is a base of 15.38 million dollars, a downside of 14.84 million, and an upside of 15.92 million. Every figure comes from `dbt build` and is guarded by 13 tests, including a check that the method beats the naive baseline overall.

## Architecture

```mermaid
flowchart TD
    RAW[raw_actuals: 48 months x 3 segments, trend, seasonality, 2025 regime change] --> STG[stg_actuals: 12-month lag and YoY growth]
    STG --> BT[int_backtest: rolling-origin, driver vs naive, strictly-prior window]
    STG --> DRV[int_forecast_drivers: base growth and volatility from last 12 months]
    BT --> MA[mart_forecast_accuracy: MAPE, bias, improvement]
    DRV --> MF[mart_forecast: base, upside, downside]
    STG --> MF
    MA -. method must beat naive .-> T[assert_method_beats_naive]
```

The integrity boundary is the backtest window: every driver in `int_backtest` is computed over months strictly before the one being forecast, so the accuracy number reflects what the model could actually have known.

## Tech stack

| Technology | Role in this project | Why chosen here |
|---|---|---|
| dbt | Lineage, tests, and the backtest as first-class models | The accuracy claim and the no-leakage rule are enforced as tests, not left to trust (see ADR-0002) |
| DuckDB | Executes the models with no server | Runs the whole backtest and forecast on a laptop and in CI; profile-swappable to a warehouse |
| SQL window functions | The rolling backtest and trailing-growth driver | Expanding and trailing windows express a rolling-origin backtest without any procedural loop |
| dbt tests | Guards on grain, scenario ordering, and method-beats-naive | Turns "the forecast is good" into a check that fails the build if it stops being true |

## Quickstart

Prerequisites: Python 3.11 or later.

```bash
pip install dbt-duckdb

git clone https://github.com/Vanithanallamothu/rolling-forecast-lab.git
cd rolling-forecast-lab
export DBT_PROFILES_DIR=.

dbt build   # runs every model and test

# see the backtest accuracy and the forward forecast
duckdb rolling_forecast_lab.duckdb -c "select * from mart_forecast_accuracy;"
duckdb rolling_forecast_lab.duckdb -c "select * from mart_forecast order by segment, month_index;"
```

## Results

Backtest accuracy over the most recent 12 months, driver method versus seasonal-naive:

```mermaid
xychart-beta
    title "Backtest MAPE, lower is better"
    x-axis [Naive baseline, Driver method]
    y-axis "MAPE percent" 0 --> 8
    bar [6.24, 3.61]
```

The driver method cuts overall forecast error from 6.24 to 3.61 percent, a 42 percent improvement, because it captures the growth the naive baseline ignores. Broken out by segment the gain is uneven: 68 percent for Enterprise, 37 percent for Mid-Market, and 13 percent for the volatile SMB segment. The forward forecast for the next 12 months, in millions of dollars:

| Scenario | FY revenue | Basis |
|---|---|---|
| Downside | 14.84 | base growth minus one standard deviation of recent volatility |
| Base | 15.38 | trailing 12-month average YoY growth |
| Upside | 15.92 | base growth plus one standard deviation |

## Performance and build

This is an analytical modeling project, so the meaningful metric is the developer and CI loop. A full `dbt build` runs 6 models and 13 tests, including the rolling backtest, against DuckDB in a few seconds on a laptop, so accuracy and the no-leakage guard are checked on every change. The backtest is expressed entirely with window functions, so it scales linearly with the length of the history and the number of segments without any change to the models.

## Architecture Decision Records

- [ADR-0001: A transparent driver forecast, not a black-box model](docs/adr/0001-driver-forecast-over-black-box.md)
- [ADR-0002: Backtest training windows must be strictly prior to the forecast month](docs/adr/0002-strictly-prior-training-window.md)

## Intentionally out of scope

The forecast is monthly revenue at segment grain, driven by a single growth driver. There is deliberately no multi-driver model (price and volume separately), no automatic detection of the regime change, and no confidence interval beyond the volatility band. Adding those without a richer dataset would be modeling for its own sake. The trigger to add a price-and-volume driver split is unit and price data at this grain; the trigger to add change-point detection is a business with frequent regime shifts where a fixed trailing window reacts too slowly.

## Security and compliance

- No secrets and no credentials: the project runs against a local DuckDB file, and a warehouse move is a profile change with managed credentials.
- The dataset is fully synthetic and deterministic, so there is no financial data in the repo or in CI logs.
- CI pins `dbt-duckdb` to a minor version for reproducible builds.

## Failure modes

- **The method stops beating naive.** If a change makes the driver method less accurate than the baseline, `assert_method_beats_naive` fails and blocks the merge. This is the primary guardrail on forecast value.
- **A scenario band inverts.** `assert_scenarios_ordered` fails if downside ever exceeds base or base exceeds upside, which would signal a sign error in the volatility band.
- **Leakage creeps back in.** The strictly-prior window is the defense; the war story below is the reminder of what it costs to get this wrong, and the honest-versus-leaky numbers are both recorded in the git history.
- **A short history.** The trailing 12-month window needs at least a year of prior data, so the backtest is scoped to months that have a full lag; earlier months are excluded rather than forecast on thin history.

## Hardest problem solved

My first backtest reported a 3.48 percent MAPE and a 44 percent improvement over the naive baseline. That was better than the model honestly earns on a series with a deliberate 2025 slowdown, and being suspicious of a too-good number is the habit that saved this project.

The cause was leakage. I had computed the growth driver with a centered window, three months on each side of the month being scored, which I had reached for as a natural way to smooth noisy month-to-month growth. But a centered window uses future months to compute the current month's driver, so the backtest was quietly scoring the model on information it could not have had at forecast time. The fix was to make the window strictly prior, a trailing 12 months ending the month before the one being forecast. The honest MAPE rose to 3.61 percent and the improvement fell to 42 percent. The flattery was small, and that is exactly the point: in a close model-versus-baseline call a fraction of a point can flip the decision to trust a model, so a backtest that flatters at all is dangerous. Fixed in commit [3be117c](../../commit/3be117c) and guarded by `assert_method_beats_naive`.

## Future work

- Split the single growth driver into separate price and volume drivers once unit and price data is available at this grain.
- Add change-point detection so the trailing window shortens automatically when a regime shift is detected, rather than lagging through it.
- Widen the backtest from one-step-ahead to a full multi-month horizon per origin, and report accuracy by horizon.
- Publish the forecast and scenario band as partitioned Parquet for a BI fan chart.
- Track live forecast error each month against the backtested MAPE; a live error that runs consistently above the backtest is the early signal that the world has changed and the model needs refitting.

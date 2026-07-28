# ADR-0002: Backtest training windows must be strictly prior to the forecast month

## Status
Accepted.

## Context
A backtest is only useful if it reproduces what the model could have known at the
time. It is easy to compute a driver, like average growth, over a window that
quietly includes the period being forecast, which makes the backtest look better
than the model would ever perform live.

## Options considered
1. **Centered smoothing window.** Common for deseasonalizing, but it uses future
   months to compute the current month's driver. In this project it understated
   MAPE at 1.53 percent and overstated the improvement over naive at 78 percent.
2. **Window including the current month.** Still leaks the target period's own
   outturn into its own forecast.
3. **Strictly prior window (chosen).** The driver for month t uses only months
   before t (a trailing window ending at t minus one).

## Decision
Every driver used in the backtest is computed over a window that ends strictly
before the month being forecast. The live forward forecast may use all actuals,
because there is no future period to leak.

## Consequences
Positive: the backtest reports an honest 1.87 percent MAPE and a 73 percent
improvement over naive, and the `assert_method_beats_naive` test guards the claim.
Negative: the honest numbers are slightly worse than the leaky ones were, which is
the entire point; a backtest that flatters the model is worse than useless.

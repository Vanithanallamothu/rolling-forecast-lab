-- Downside must never exceed base, and base must never exceed upside.
select *
from {{ ref('mart_forecast') }}
where forecast_downside > forecast_base
   or forecast_base > forecast_upside

-- 05 | Late delivery rate with a 3-month moving average
--
-- Business question:
--   Is delivery performance getting better or worse once the month-to-month
--   noise is smoothed out?
--
-- Window function used:
--   AVG(x) OVER (ORDER BY month ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)
--     the "frame" (ROWS BETWEEN ...) tells the window to look at the current
--     row and the two before it, so this is a 3-month moving average. The
--     first two months only have 1 and 2 months to average, so they are
--     blanked out to avoid a misleading number.
--   LAG() is added to show the change against the previous month.
--
-- Notes:
--   * Delivered orders only, grouped by the month the order was placed.
--   * Full months only (Jan 2017 to Aug 2018).
--   * A simple average of monthly rates is used (each month counts equally).

with monthly as (
    select
        d.year_month,
        count(*)                                      as delivered_orders,
        count(*) filter (where o.is_late)             as late_orders,
        100.0 * count(*) filter (where o.is_late) / count(*) as late_rate_pct
    from marts.fct_orders o
    join marts.dim_date d
        on d.date_key = o.order_date_key
    where o.is_delivered
      and o.delivered_date is not null
      and d.year_month between '2017-01' and '2018-08'
    group by d.year_month
),

smoothed as (
    select
        *,
        avg(late_rate_pct) over (
            order by year_month
            rows between 2 preceding and current row
        ) as moving_avg_3m,
        row_number() over (order by year_month) as month_number,
        lag(late_rate_pct) over (order by year_month) as prev_rate
    from monthly
)

select
    year_month,
    delivered_orders,
    late_orders,
    round(late_rate_pct, 2)                                                 as late_rate_pct,
    case when month_number >= 3 then round(moving_avg_3m, 2) end            as moving_avg_3m_pct,
    round(late_rate_pct - prev_rate, 2)                                     as change_vs_prev_month_pts
from smoothed
order by year_month;

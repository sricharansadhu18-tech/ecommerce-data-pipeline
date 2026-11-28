-- 01 | Monthly revenue, month-over-month growth and running total
--
-- Business question:
--   How is revenue trending, and how much did each month grow or shrink
--   compared with the month before?
--
-- Window functions used:
--   LAG(x) OVER (ORDER BY month)  -> reads the value from the previous row,
--                                    so every month can "see" last month.
--   SUM(x) OVER (ORDER BY month)  -> with an ORDER BY and no PARTITION BY this
--                                    is a running total from the first month
--                                    to the current one.
--
-- Notes:
--   * Revenue = merchandise value (item prices, freight excluded).
--   * Cancelled and unavailable orders are left out.
--   * The data has no orders in Nov 2016 and only a handful in Sep/Oct 2018,
--     so the analysis uses full months only (Jan 2017 to Aug 2018). Without
--     that, LAG would compare a month with a gap or a half-empty month.

with monthly as (
    select
        d.year_month,
        count(*)                                  as orders,
        sum(coalesce(o.item_price_total, 0))      as revenue
    from marts.fct_orders o
    join marts.dim_date d
        on d.date_key = o.order_date_key
    where o.order_status not in ('canceled', 'unavailable')
      and d.year_month between '2017-01' and '2018-08'
    group by d.year_month
)

select
    year_month,
    orders,
    round(revenue, 2)                                              as revenue,
    round(lag(revenue) over (order by year_month), 2)              as prev_month_revenue,
    round(
        100.0 * (revenue - lag(revenue) over (order by year_month))
        / nullif(lag(revenue) over (order by year_month), 0)
    , 1)                                                           as mom_growth_pct,
    round(sum(revenue) over (order by year_month), 2)              as running_total
from monthly
order by year_month;

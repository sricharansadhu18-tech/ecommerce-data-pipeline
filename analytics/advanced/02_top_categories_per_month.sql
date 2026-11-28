-- 02 | Top 3 product categories in every month
--
-- Business question:
--   Which categories earn the most each month, and does the leader change
--   (for example around Black Friday)?
--
-- Window functions used:
--   RANK() OVER (PARTITION BY month ORDER BY revenue DESC)
--     PARTITION BY month restarts the ranking for each month.
--     ORDER BY revenue DESC gives rank 1 to the biggest category.
--     RANK leaves a gap after a tie (1, 2, 2, 4); DENSE_RANK would not
--     (1, 2, 2, 3). There are no ties in this data, so either gives the same
--     answer here, but DENSE_RANK is the safer choice when ties are likely.
--
-- Why a CTE?
--   A window function cannot be used in WHERE, so the ranking is calculated
--   first and the "top 3" filter is applied in the outer query.
--
-- Notes:
--   Revenue = item prices, excluding cancelled and unavailable orders.
--   Full months only (Jan 2017 to Aug 2018).

with category_month as (
    select
        d.year_month,
        coalesce(i.product_category_name_english, 'unknown') as category,
        sum(i.price)                                         as revenue
    from marts.fct_order_items i
    join marts.dim_date d
        on d.date_key = i.order_date_key
    where i.order_status not in ('canceled', 'unavailable')
      and d.year_month between '2017-01' and '2018-08'
    group by 1, 2
),

ranked as (
    select
        year_month,
        category,
        revenue,
        rank() over (partition by year_month order by revenue desc) as revenue_rank,
        round(
            100.0 * revenue / sum(revenue) over (partition by year_month)
        , 1)                                                              as pct_of_month
    from category_month
)

select
    year_month,
    revenue_rank,
    category,
    round(revenue, 2) as revenue,
    pct_of_month
from ranked
where revenue_rank <= 3
order by year_month, revenue_rank, category;

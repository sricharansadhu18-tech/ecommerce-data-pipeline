-- 04 | Seller ranking and revenue quartiles
--
-- Business question:
--   How concentrated is revenue? Do a few sellers produce most of it?
--
-- Window functions used:
--   RANK()  OVER (ORDER BY revenue DESC)
--     ranks every seller by revenue; 1 = biggest seller.
--   NTILE(4) OVER (ORDER BY revenue DESC)
--     splits the ranked sellers into 4 equal-sized buckets. Quartile 1 is the
--     top 25% of sellers, quartile 4 the bottom 25%.
--   SUM(revenue) OVER ()
--     an empty OVER () means "the whole table", which gives total revenue on
--     every row so each seller's share can be calculated.
--
-- Notes:
--   Revenue = item prices, excluding cancelled and unavailable orders.
--   Only sellers with at least one valid sale are included.

with seller_revenue as (
    select
        seller_id,
        count(distinct order_id) as orders,
        sum(price)               as revenue
    from marts.fct_order_items
    where order_status not in ('canceled', 'unavailable')
    group by seller_id
),

ranked as (
    select
        seller_id,
        orders,
        revenue,
        rank()    over (order by revenue desc) as revenue_rank,
        ntile(4)  over (order by revenue desc) as quartile,
        revenue / sum(revenue) over ()         as revenue_share
    from seller_revenue
)

select
    quartile,
    count(*)                                  as sellers,
    min(revenue_rank)                         as best_rank,
    max(revenue_rank)                         as worst_rank,
    sum(orders)                               as orders,
    round(sum(revenue), 2)                    as revenue,
    round(100 * sum(revenue_share), 1)        as pct_of_total_revenue,
    round(avg(revenue), 2)                    as avg_revenue_per_seller
from ranked
group by quartile
order by quartile;

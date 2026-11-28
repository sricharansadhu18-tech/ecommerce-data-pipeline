-- 03 | First order, repeat purchases and days between orders
--
-- Business question:
--   How many customers come back for a second order, and how long do they
--   wait before they do?
--
-- Window functions used:
--   ROW_NUMBER() OVER (PARTITION BY customer ORDER BY order time)
--     numbers each customer's orders 1, 2, 3 ... in the order they were placed.
--     Order number 1 is the customer's first order.
--   LAG(order_date) OVER (PARTITION BY customer ORDER BY order time)
--     gives the date of the same customer's previous order, so subtracting
--     it from the current date gives the days between orders.
--
-- Notes:
--   * In the Olist data customer_id changes with every order, so the real
--     person is identified with customer_unique_id.
--   * Cancelled and unavailable orders are left out.
--   * order_id is used as a tie-breaker so the numbering is repeatable when a
--     customer placed two orders on the same day.

with customer_orders as (
    select
        customer_unique_id,
        order_id,
        order_date,
        coalesce(item_price_total, 0) as revenue,
        row_number() over (
            partition by customer_unique_id
            order by order_date, order_id
        ) as order_number,
        lag(order_date) over (
            partition by customer_unique_id
            order by order_date, order_id
        ) as previous_order_date
    from marts.fct_orders
    where order_status not in ('canceled', 'unavailable')
),

with_gap as (
    select
        *,
        order_date - previous_order_date as days_since_previous
    from customer_orders
)

select
    case when order_number >= 4 then '4+' else order_number::text end   as order_number,
    count(*)                                                            as orders,
    count(distinct customer_unique_id)                                  as customers,
    round(avg(revenue), 2)                                              as avg_order_value,
    round(avg(days_since_previous), 1)                                  as avg_days_since_previous,
    percentile_cont(0.5) within group (order by days_since_previous)    as median_days_since_previous,
    count(*) filter (where days_since_previous = 0)                     as same_day_repeat_orders
from with_gap
group by 1
order by 1;

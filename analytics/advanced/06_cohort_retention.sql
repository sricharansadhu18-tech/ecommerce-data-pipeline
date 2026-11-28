-- 06 | Cohort retention by first purchase month
--
-- Business question:
--   Of the customers who made their first purchase in a given month, what
--   share ordered again 1, 2, 3 ... months later?
--
-- Window function used:
--   MIN(order_month) OVER (PARTITION BY customer)
--     puts the customer's first purchase month on every one of their orders.
--     That month is the customer's "cohort". Months since the cohort month
--     is then a simple subtraction.
--
-- Notes:
--   * Customers are identified by customer_unique_id.
--   * Cancelled and unavailable orders are left out.
--   * Cohorts are limited to Jan 2017 to Dec 2017 so each one has at least
--     8 months of history in the data (the data ends in Aug 2018).
--   * Retention at month N = customers with an order exactly N months after
--     their first order month / customers in the cohort.

with orders_by_month as (
    select
        customer_unique_id,
        date_trunc('month', order_date)::date as order_month
    from marts.fct_orders
    where order_status not in ('canceled', 'unavailable')
),

with_cohort as (
    select
        customer_unique_id,
        order_month,
        min(order_month) over (partition by customer_unique_id) as cohort_month
    from orders_by_month
),

cohort_activity as (
    select
        cohort_month,
        (extract(year from age(order_month, cohort_month)) * 12
         + extract(month from age(order_month, cohort_month)))::int as months_since_first,
        count(distinct customer_unique_id) as customers
    from with_cohort
    where cohort_month between date '2017-01-01' and date '2017-12-01'
    group by 1, 2
)

select
    to_char(cohort_month, 'YYYY-MM')                                       as cohort,
    max(customers) filter (where months_since_first = 0)                   as cohort_size,
    round(100.0 * max(customers) filter (where months_since_first = 1)
        / max(customers) filter (where months_since_first = 0), 2)         as m1_pct,
    round(100.0 * max(customers) filter (where months_since_first = 2)
        / max(customers) filter (where months_since_first = 0), 2)         as m2_pct,
    round(100.0 * max(customers) filter (where months_since_first = 3)
        / max(customers) filter (where months_since_first = 0), 2)         as m3_pct,
    round(100.0 * max(customers) filter (where months_since_first = 6)
        / max(customers) filter (where months_since_first = 0), 2)         as m6_pct
from cohort_activity
group by cohort_month
order by cohort_month;

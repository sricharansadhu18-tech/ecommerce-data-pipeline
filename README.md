# E-Commerce Data Pipeline

Status: in progress (started November 2026), learning the modern data stack. Advanced SQL analysis is done; incremental dbt models and a Power BI layer are next.

I'm building an analytics pipeline on the public [Olist Brazilian e-commerce](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) dataset (~99k orders, 2016–2018).

Python loads the CSVs into PostgreSQL, dbt models a star schema with tests, Airflow runs the job, and Metabase shows the dashboard. The stack starts with one Docker Compose command.

![Metabase dashboard](screenshots/metabase-dashboard-hero.png)

## What it does

```text
Olist CSVs  →  Python ingest  →  Postgres (raw)
                                      ↓
                              dbt staging → intermediate → marts
                                      ↓
                         Airflow: ingest → deps → run → test
                                      ↓
                                   Metabase
```

| Layer | Tool | Notes |
| --- | --- | --- |
| Ingest | Python + `COPY` | Nine tables into `raw` |
| Transform | dbt-postgres | Staging, intermediate, marts |
| Orchestration | Airflow 2.10 | Daily at 06:00 |
| BI | Metabase | KPI dashboard |
| Infra | Docker Compose | Postgres + Airflow + Metabase |

Data model: `fct_orders`, `fct_order_items`, plus `dim_customers`, `dim_products`, `dim_sellers`, `dim_date`. Reporting marts feed the dashboard (`mart_monthly_revenue`, `mart_category_performance`, `mart_delivery_reviews`, `mart_late_delivery_by_state`).

![Star schema](screenshots/star-schema.png)

## Main finding

Late deliveries are only **6.8%** of delivered orders, but they pull the average review score from **4.29 → 2.27**. From what I have looked at so far, delivery speed has a clearer link to satisfaction than the other factors I checked.

A few other numbers from the marts:

- Payment volume **R$ 16.0M**, AOV **R$ 160.99**, average review **4.09**
- Repeat customers: **3.12%** (2,997 of 96,096)
- Black Friday peak: Nov 2017, **R$ 1.19M**
- Highest late rates among larger states: AL **21.4%**, MA **17.4%**, RJ **12.1%**; SP is **4.5%**

![Late delivery vs reviews](screenshots/metabase-dashboard-lower.png)

## Data cleaning (what actually changed)

I kept dirty business facts and fixed naming / grain issues in staging instead of imputing:

- Geolocation: dropped 261k exact duplicate rows, then rolled up to 19,015 zip prefixes
- ZIP codes left-padded to 5 digits; city names unaccented / title-cased
- Product `lenght` typos renamed; missing categories → `unknown`
- Reviews kept at `(review_id, order_id)` because some `review_id`s repeat across orders
- **8 orders** marked delivered with a null delivery date — left as-is and flagged by a dbt warning (not “fixed”)

Data quality report (before vs after cleaning):

![Data quality before and after](screenshots/cleaning/data-quality-before-after.png)

Raw checks I ran on the source files:

![Raw exploratory profile](screenshots/cleaning/raw-eda-notebook.png)

Cleaning logic in the dbt staging models:

![dbt staging cleaning code](screenshots/cleaning/code-staging.png)

## Advanced SQL analysis

Six window-function queries run against the dbt marts in [`analytics/advanced/`](analytics/advanced/). Each file starts with the business question and a plain-English note on how the window function works, and the output of every query is saved in [`analytics/advanced/results/`](analytics/advanced/results/).

| File | Business question | Window functions |
| --- | --- | --- |
| [`01_monthly_revenue_growth.sql`](analytics/advanced/01_monthly_revenue_growth.sql) | Monthly revenue, month-over-month growth, running total | `LAG`, `SUM() OVER` |
| [`02_top_categories_per_month.sql`](analytics/advanced/02_top_categories_per_month.sql) | Top 3 categories in each month | `RANK`, `PARTITION BY` |
| [`03_customer_repeat_purchases.sql`](analytics/advanced/03_customer_repeat_purchases.sql) | How many customers reorder, and after how many days | `ROW_NUMBER`, `LAG` |
| [`04_seller_revenue_quartiles.sql`](analytics/advanced/04_seller_revenue_quartiles.sql) | How concentrated is revenue across sellers | `RANK`, `NTILE`, `SUM() OVER ()` |
| [`05_late_delivery_moving_average.sql`](analytics/advanced/05_late_delivery_moving_average.sql) | Late delivery rate with a 3-month moving average | `AVG() OVER (ROWS BETWEEN ...)`, `LAG` |
| [`06_cohort_retention.sql`](analytics/advanced/06_cohort_retention.sql) | Retention by first purchase month | `MIN() OVER (PARTITION BY ...)` |

Revenue here means item prices (freight excluded), and cancelled and unavailable orders are left out. Time-based queries use full months only (January 2017 to August 2018), because the data has no orders in November 2016 and only a few in September and October 2018, which would distort `LAG` and the moving average.

What the queries show:

- **Revenue.** R$ 13.45M over the 20 full months. November 2017 was the first month above R$ 1M (R$ 1,003,862, up 52.1% on October) and December fell back 26.1%. In 2018, monthly revenue stayed in a band of roughly R$ 0.84M to R$ 0.99M instead of continuing to grow.
- **Categories.** `health_beauty` is in the top 3 in 15 of the 20 months, `bed_bath_table` in 12 and `watches_gifts` in 11. `watches_gifts` was number 1 most often (6 months), and `health_beauty` led the last three months (June to August 2018, 14.2% of August revenue).
- **Repeat customers.** Of 94,990 customers, 2,888 (3.0%) placed a second order. The median wait was 28 days, but the average was 80.8 days, so a few customers waited very long. 869 of those second orders (30%) were placed on the same day as the first.
- **Sellers.** The top quartile of sellers (764 sellers) brought in 87.0% of revenue. The bottom half brought in 3.3%.
- **Late deliveries.** The monthly late rate was 2.8% to 6.6% for most of 2017, then jumped to 12.4% in November 2017 (Black Friday), 14.1% in February 2018 and 19.0% in March 2018. The 3-month moving average peaked at 12.9% in March 2018 and was back to 3.6% by August 2018.
- **Retention.** Between 0.22% and 0.71% of each 2017 cohort ordered again in the following month. Repeat buying is rare in this dataset, which matches the repeat-customer rate above.

These percentages exclude cancelled and unavailable orders, so the repeat customer rate (3.0%) is slightly different from the 3.12% in the main finding above, which counts every order.

![Monthly revenue and growth](screenshots/advanced-sql/01_monthly_revenue_growth.png)

![Late delivery moving average](screenshots/advanced-sql/05_late_delivery_moving_average.png)

![Seller quartiles](screenshots/advanced-sql/04_seller_revenue_quartiles.png)

To rerun against a local Postgres that has the marts built:

```bash
./analytics/advanced/run_all.sh                       # writes analytics/advanced/results/*.csv
python3 scripts/render_advanced_sql_charts.py         # needs pandas and matplotlib
```

## Tests

About 96 dbt tests (`unique`, `not_null`, `relationships`, `accepted_values`, plus a few singular SQL checks). Last run: **95 passed, 1 warning** (those eight missing delivery dates).

![dbt test results](screenshots/cleaning/dbt-test-results.png)

![Airflow DAG](screenshots/airflow-dag-run.png)

## Challenges I ran into

A few things that slowed me down or that I chose not to hide:

- The first Airflow run failed because dbt could not write `target/` and `logs/` to the bind mount. I pointed those directories at `/tmp` instead.
- Docker bind mounts looked empty at first, so the containers were not seeing the project files until I fixed the volume paths.
- Eight orders are marked delivered but have no delivery date. I left them as a dbt warning rather than filling in a date.
- 789 `review_id` values are reused across different orders, so I kept reviews at the `(review_id, order_id)` grain instead of treating `review_id` as unique.

## Roadmap

Done so far:

- [x] Ingest the CSVs into PostgreSQL
- [x] dbt star schema (staging, intermediate, marts)
- [x] Data cleaning in staging
- [x] dbt tests
- [x] Airflow DAG
- [x] Metabase dashboard
- [x] Docker Compose for the local stack
- [x] SQL window-function analysis

Still to do:

- [ ] Incremental dbt models
- [ ] dbt snapshots for customers
- [ ] More tests
- [ ] A Power BI version of the dashboard
- [ ] CI later

## Run it locally

Needs Docker.

```bash
cp .env.example .env
./scripts/download_data.sh   # public Olist mirror, no Kaggle login
docker compose up --build
```

| Service | URL | Login |
| --- | --- | --- |
| Airflow | http://localhost:8080 | see `.env` |
| Metabase | http://localhost:3000 | created by setup script |
| Postgres | localhost:5432 | see `.env` |

Trigger the DAG `ecommerce_analytics_pipeline` once it appears (tasks: `ingest_olist` → `dbt_deps` → `dbt_run` → `dbt_test`). After a green run:

```bash
python3 scripts/setup_metabase.py
```


Sample SQL lives in [`analytics/sample_queries.sql`](analytics/sample_queries.sql).

## Project layout

```text
airflow/dags/     DAG definition
analytics/        sample SQL and advanced window-function analysis against marts
data/raw/         CSVs (gitignored; download script fills this)
dbt/              models, tests, packages
docker/           Postgres init + Airflow image
scripts/          download, Metabase setup, screenshot helpers
src/ingest.py     CSV → raw schema
screenshots/      dashboard / DAG / lineage captures
tests/            Python unit tests for ingest
```

## Notes

- Credentials in `.env.example` are local demos only.
- Dataset licence is [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/) — attribute Olist; don’t use commercially. CSVs are not committed here.
- Extract source: [olist/work-at-olist-data](https://github.com/olist/work-at-olist-data/tree/master/datasets) (same data as the Kaggle publish).

## License

Code is MIT (see [`LICENSE`](LICENSE)). The Olist dataset remains under its own CC BY-NC-SA terms.

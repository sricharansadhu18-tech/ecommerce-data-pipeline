#!/usr/bin/env python3
"""Plot the advanced SQL results (CSV files) into PNGs under screenshots/advanced-sql/.

Run analytics/advanced/run_all.sh first so the CSV files exist.
"""

from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
RESULTS = ROOT / "analytics" / "advanced" / "results"
OUT = ROOT / "screenshots" / "advanced-sql"
OUT.mkdir(parents=True, exist_ok=True)

BLUE = "#2F6DB5"
ORANGE = "#E07B39"
GREY = "#6B7280"

plt.rcParams.update({
    "font.family": "DejaVu Sans",
    "axes.spines.top": False,
    "axes.spines.right": False,
    "axes.grid": True,
    "grid.alpha": 0.25,
})


def monthly_revenue():
    df = pd.read_csv(RESULTS / "01_monthly_revenue_growth.csv")
    fig, (ax1, ax2) = plt.subplots(
        2, 1, figsize=(11, 7), sharex=True, gridspec_kw={"height_ratios": [3, 2]}
    )
    ax1.bar(df["year_month"], df["revenue"] / 1e3, color=BLUE)
    ax1.set_ylabel("Revenue (R$ thousand)")
    ax1.set_title("Monthly revenue and month-over-month growth (Jan 2017 to Aug 2018)",
                  loc="left", fontsize=13, fontweight="bold")
    ax1b = ax1.twinx()
    ax1b.plot(df["year_month"], df["running_total"] / 1e6, color=ORANGE, marker="o", ms=3)
    ax1b.set_ylabel("Running total (R$ million)", color=ORANGE)
    ax1b.grid(False)
    ax1b.spines["right"].set_visible(True)

    growth = df.dropna(subset=["mom_growth_pct"])
    colors = [BLUE if v >= 0 else "#C0392B" for v in growth["mom_growth_pct"]]
    ax2.bar(growth["year_month"], growth["mom_growth_pct"], color=colors)
    ax2.axhline(0, color=GREY, lw=0.8)
    ax2.set_ylabel("MoM growth (%)")
    ax2.set_ylim(-40, 60)
    ax2.text(len(growth), -37, "Feb 2017 (+104%) is cut off: very small starting month", fontsize=8, color=GREY, ha="right", va="bottom")
    plt.setp(ax2.get_xticklabels(), rotation=60, ha="right")
    fig.text(0.01, 0.005,
             "Source: marts.fct_orders, LAG() and SUM() OVER (ORDER BY month). "
             "Excludes cancelled and unavailable orders.",
             fontsize=8, color=GREY)
    fig.tight_layout(rect=(0, 0.02, 1, 1))
    fig.savefig(OUT / "01_monthly_revenue_growth.png", dpi=150)
    plt.close(fig)


def late_delivery():
    df = pd.read_csv(RESULTS / "05_late_delivery_moving_average.csv")
    fig, ax = plt.subplots(figsize=(11, 5.5))
    ax.bar(df["year_month"], df["late_rate_pct"], color="#B8C7DD", label="Monthly late rate")
    ax.plot(df["year_month"], df["moving_avg_3m_pct"], color=ORANGE, marker="o", lw=2.2,
            label="3-month moving average")
    ax.set_ylabel("Late deliveries (% of delivered orders)")
    ax.set_title("Late delivery rate with a 3-month moving average",
                 loc="left", fontsize=13, fontweight="bold")
    peak = df.loc[df["moving_avg_3m_pct"].idxmax()]
    ax.annotate(f"Peak 3-month average: {peak['moving_avg_3m_pct']:.1f}%\n({peak['year_month']})",
                xy=(peak["year_month"], peak["moving_avg_3m_pct"]),
                xytext=(14.7, 15.5), arrowprops=dict(arrowstyle="->", color=GREY), fontsize=9)
    ax.legend(frameon=False, loc="upper left")
    plt.setp(ax.get_xticklabels(), rotation=60, ha="right")
    fig.text(0.01, 0.005,
             "Source: marts.fct_orders, AVG() OVER (... ROWS BETWEEN 2 PRECEDING AND CURRENT ROW). "
             "Delivered orders, grouped by order month.",
             fontsize=8, color=GREY)
    fig.tight_layout(rect=(0, 0.02, 1, 1))
    fig.savefig(OUT / "05_late_delivery_moving_average.png", dpi=150)
    plt.close(fig)


def seller_quartiles():
    df = pd.read_csv(RESULTS / "04_seller_revenue_quartiles.csv")
    names = ["Q1 (top 25%)", "Q2", "Q3", "Q4 (bottom 25%)"]
    labels = [f"{n}\n{s} sellers" for n, s in zip(names, df["sellers"])]
    fig, ax = plt.subplots(figsize=(8, 5.2))
    bars = ax.bar(labels, df["pct_of_total_revenue"], color=[BLUE, "#6C9BD1", "#A9C4E4", "#D3E0F0"])
    for bar, pct in zip(bars, df["pct_of_total_revenue"]):
        ax.text(bar.get_x() + bar.get_width() / 2, pct + 1.2, f"{pct:.1f}%",
                ha="center", fontweight="bold")
    ax.set_ylim(0, 100)
    ax.set_ylabel("Share of total revenue (%)")
    ax.set_title("Seller revenue concentration by NTILE(4) quartile",
                 loc="left", fontsize=13, fontweight="bold")
    fig.text(0.01, 0.005, "Source: marts.fct_order_items, NTILE(4) OVER (ORDER BY revenue DESC).",
             fontsize=8, color=GREY)
    fig.tight_layout(rect=(0, 0.03, 1, 1))
    fig.savefig(OUT / "04_seller_revenue_quartiles.png", dpi=150)
    plt.close(fig)


if __name__ == "__main__":
    monthly_revenue()
    late_delivery()
    seller_quartiles()
    print(f"saved charts to {OUT}")

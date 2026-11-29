"""Draw the README charts from the built DuckDB tables.

Run after `dbt build`. Reads olist.duckdb (read-only) and writes PNG files
to images/. Every number on the charts comes from the database.
"""

from pathlib import Path

import duckdb
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.ticker import PercentFormatter

PROJECT_DIR = Path(__file__).resolve().parent.parent
DB_PATH = PROJECT_DIR / "olist.duckdb"
IMAGES_DIR = PROJECT_DIR / "images"

# colors
SURFACE = "#fcfcfb"
INK = "#0b0b0b"
INK_2 = "#52514e"
MUTED = "#898781"
GRID = "#e1e0d9"
BASELINE = "#c3c2b7"
BLUE = "#2a78d6"     # on time
ORANGE = "#eb6834"   # late

plt.rcParams.update({
    "font.family": "DejaVu Sans",
    "figure.facecolor": SURFACE,
    "axes.facecolor": SURFACE,
    "axes.edgecolor": BASELINE,
    "axes.labelcolor": INK_2,
    "xtick.color": MUTED,
    "ytick.color": MUTED,
    "text.color": INK,
})

FIG_SIZE = (8, 4.5)   # 1200 x 675 px at 150 dpi
DPI = 150


def add_titles(fig, title, subtitle):
    fig.text(0.5, 0.94, title, fontsize=15, fontweight="bold", color=INK, ha="center", va="top")
    fig.text(0.5, 0.875, subtitle, fontsize=9.5, color=INK_2, ha="center", va="top")


def style_axes(ax):
    for side in ("top", "right", "left"):
        ax.spines[side].set_visible(False)
    ax.spines["bottom"].set_color(BASELINE)
    ax.tick_params(axis="both", length=0, labelsize=9.5)
    ax.grid(axis="y", color=GRID, linewidth=0.8)
    ax.set_axisbelow(True)


def chart_reviews_late_vs_on_time(con):
    rows = con.execute("""
        select
            review_score,
            count(*) filter (where is_late)      as late,
            count(*) filter (where not is_late)  as on_time
        from main.fct_orders
        where is_late is not null
          and review_score is not null
        group by review_score
        order by review_score
    """).fetchall()

    stars = [r[0] for r in rows]
    late_total = sum(r[1] for r in rows)
    on_time_total = sum(r[2] for r in rows)
    late_share = [r[1] / late_total for r in rows]
    on_time_share = [r[2] / on_time_total for r in rows]
    late_avg = sum(s * r[1] for s, r in zip(stars, rows)) / late_total
    on_time_avg = sum(s * r[2] for s, r in zip(stars, rows)) / on_time_total

    fig, ax = plt.subplots(figsize=FIG_SIZE, dpi=DPI)
    fig.subplots_adjust(left=0.08, right=0.97, top=0.72, bottom=0.13)
    add_titles(
        fig,
        "More Than Half of Late Orders Get a 1-Star Review",
        "Share of Reviews by Star Rating, Delivered Orders",
    )

    width = 0.36
    x = list(range(len(stars)))
    ax.bar([i - width / 2 - 0.01 for i in x], late_share, width, color=ORANGE, zorder=2,
           label=f"Late  ({late_total:,} Orders, Avg {late_avg:.2f})")
    ax.bar([i + width / 2 + 0.01 for i in x], on_time_share, width, color=BLUE, zorder=2,
           label=f"On Time  ({on_time_total:,} Orders, Avg {on_time_avg:.2f})")

    # label only the two bars the story is about
    i_late = late_share.index(max(late_share))
    i_on = on_time_share.index(max(on_time_share))
    ax.text(i_late - width / 2 - 0.01, late_share[i_late] + 0.015, f"{late_share[i_late]:.0%}",
            ha="center", va="bottom", fontsize=10, fontweight="bold", color=INK)
    ax.text(i_on + width / 2 + 0.01, on_time_share[i_on] + 0.015, f"{on_time_share[i_on]:.0%}",
            ha="center", va="bottom", fontsize=10, fontweight="bold", color=INK)

    ax.set_xticks(x)
    ax.set_xticklabels([f"{s} Star" if s == 1 else f"{s} Stars" for s in stars])
    ax.yaxis.set_major_formatter(PercentFormatter(1.0, decimals=0))
    ax.set_ylim(0, 0.72)
    ax.set_yticks([0, 0.25, 0.5])
    style_axes(ax)
    ax.tick_params(axis="x", labelsize=10, labelcolor=INK_2)

    legend = fig.legend(loc="upper center", ncol=2, frameon=False, fontsize=9.5,
                        bbox_to_anchor=(0.5, 0.83), handlelength=1, handleheight=1,
                        columnspacing=2.5)
    for text in legend.get_texts():
        text.set_color(INK_2)

    fig.text(0.06, 0.03, "Source: Olist Brazilian E-Commerce Data, 2016–2018", fontsize=8, color=MUTED)
    out = IMAGES_DIR / "reviews_late_vs_on_time.png"
    fig.savefig(out, dpi=DPI, facecolor=SURFACE)
    plt.close(fig)
    print(f"wrote {out.relative_to(PROJECT_DIR)}")


def chart_seller_late_rate_vs_review(con):
    rows = con.execute("""
        select
            cast(late_rate as double)         as late_rate,
            cast(avg_review_score as double)  as avg_review_score
        from main.dim_sellers
        where has_enough_orders
          and late_rate is not null
          and avg_review_score is not null
    """).fetchall()
    correlation = con.execute("""
        select corr(late_rate, avg_review_score)
        from main.dim_sellers
        where has_enough_orders
    """).fetchone()[0]

    late_rate = [r[0] for r in rows]
    review = [r[1] for r in rows]

    # least-squares trend line
    n = len(rows)
    mean_x = sum(late_rate) / n
    mean_y = sum(review) / n
    slope = (sum((x - mean_x) * (y - mean_y) for x, y in zip(late_rate, review))
             / sum((x - mean_x) ** 2 for x in late_rate))
    intercept = mean_y - slope * mean_x
    x_line = [0, max(late_rate)]
    y_line = [intercept + slope * x for x in x_line]

    fig, ax = plt.subplots(figsize=FIG_SIZE, dpi=DPI)
    fig.subplots_adjust(left=0.08, right=0.97, top=0.78, bottom=0.17)
    add_titles(
        fig,
        "Sellers Who Deliver Late More Often Get Lower Reviews",
        f"{n:,} Sellers With 30+ Delivered Orders  ·  One Dot per Seller, Line Shows Trend  ·  Correlation {correlation:.2f}".replace("-", "−"),
    )

    ax.scatter(late_rate, review, s=34, color=BLUE, alpha=0.55,
               edgecolors=SURFACE, linewidths=0.8, zorder=2)
    ax.plot(x_line, y_line, color=INK_2, linewidth=2, solid_capstyle="round", zorder=3)

    ax.xaxis.set_major_formatter(PercentFormatter(1.0, decimals=0))
    ax.set_xlim(-0.01, max(late_rate) + 0.02)
    ax.set_ylim(min(2.0, min(review) - 0.2), 5.15)
    ax.set_xlabel("Share of Orders Delivered Late", fontsize=9.5, labelpad=8)
    ax.set_ylabel("Average Review Score", fontsize=9.5, labelpad=8)
    style_axes(ax)

    fig.text(0.06, 0.03, "Source: Olist Brazilian E-Commerce Data, 2016–2018", fontsize=8, color=MUTED)
    out = IMAGES_DIR / "seller_late_rate_vs_review.png"
    fig.savefig(out, dpi=DPI, facecolor=SURFACE)
    plt.close(fig)
    print(f"wrote {out.relative_to(PROJECT_DIR)}")


def main() -> None:
    if not DB_PATH.exists():
        raise SystemExit(f"{DB_PATH.name} not found. Run scripts/load_raw.py and dbt build first.")
    IMAGES_DIR.mkdir(exist_ok=True)
    con = duckdb.connect(str(DB_PATH), read_only=True)
    chart_reviews_late_vs_on_time(con)
    chart_seller_late_rate_vs_review(con)
    con.close()


if __name__ == "__main__":
    main()
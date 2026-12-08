import os
import sys

import matplotlib
matplotlib.use("Agg")           
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

DB_NAME = "first_nbu_project"
VIEW_ALL = "scatter_lag3_secondary"               # view з усіма місяцями
VIEW_CLEAN = "scatter_lag3_secondary_without_quarantine"  # view без карантину
RATE_COL = "rate_clean"                         # назва стовпця зі ставкою у view
VOL_COL = "vol_lead3"                           # назва стовпця з обсягом у view
LAG = 3                                         # на скільки місяців обсяг іде після ставки
RATE_NAME = "вторинна"                          # "первинна" або "вторинна" (лише для підпису)
OUT_FILE = "scatter_lag3_secondary.png"           # куди зберегти картинку


def _read_view(engine, view):
    # перейменовуємо стовпці view на стандартні rate_pp / vol_lead
    return pd.read_sql(
        f"SELECT kr_month, {RATE_COL} AS rate_pp, {VOL_COL} AS vol_lead FROM {view} ORDER BY kr_month",
        engine,
    )


def load_data():
    from sqlalchemy import create_engine, URL
    engine = create_engine(
        URL.create(
            "postgresql+psycopg2",
            username="postgres",
            password=os.environ["PGPASSWORD"],
            host="localhost",
            port=5432,
            database=DB_NAME,
        ),
        connect_args={"options": "-c lc_messages=C"},
    )
    return _read_view(engine, VIEW_ALL), _read_view(engine, VIEW_CLEAN)


def build_frame(df_all, df_clean):
    """Об'єднує дві view: карантинні точки = є в df_all, але немає в df_clean."""
    df = df_all.dropna(subset=["rate_pp", "vol_lead"]).copy()
    df["kr_month"] = pd.to_datetime(df["kr_month"])
    clean_months = set(pd.to_datetime(df_clean.dropna(subset=["rate_pp", "vol_lead"])["kr_month"]))
    df["is_covid"] = ~df["kr_month"].isin(clean_months)
    df["rate_pp"] = df["rate_pp"].astype(float)
    df["vol_lead"] = df["vol_lead"].astype(float)
    return df


def correlations(x, y):
    """Пірсон і Спірмен (Спірмен = кореляція рангів, scipy не потрібен)."""
    if len(x) < 3:
        return np.nan, np.nan
    return x.corr(y), x.rank().corr(y.rank())


def make_plot(df, out_file=OUT_FILE, lag=LAG, rate_name=RATE_NAME):
    clean = df[~df["is_covid"]]
    covid = df[df["is_covid"]]

    n_all, n_clean = len(df), len(clean)
    rp_all, rs_all = correlations(df["rate_pp"], df["vol_lead"])
    rp_cl, rs_cl = correlations(clean["rate_pp"], clean["vol_lead"])

    fig, ax = plt.subplots(figsize=(10, 7))

    ax.scatter(clean["rate_pp"], clean["vol_lead"], s=60, color="#1f77b4",
               zorder=3, label="звичайні місяці")
    ax.scatter(covid["rate_pp"], covid["vol_lead"], s=70, color="#ff7f0e",
               marker="s", zorder=3, label="місяці карантину")

    # підписи точок місяцями
    for _, row in df.iterrows():
        label = pd.to_datetime(row["kr_month"]).strftime("%Y-%m")
        ax.annotate(label, (row["rate_pp"], row["vol_lead"]),
                    textcoords="offset points", xytext=(5, 5), fontsize=8)

    # дві лінії тренду
    if n_all >= 3:
        k, b = np.polyfit(df["rate_pp"], df["vol_lead"], 1)
        xs = np.linspace(df["rate_pp"].min(), df["rate_pp"].max(), 50)
        ax.plot(xs, k * xs + b, color="gray", linestyle="--", linewidth=1.5,
                label=f"тренд, усі точки (нахил {k:.1f}): "
                      f"n={n_all}, Пірсон={rp_all:.2f}, Спірмен={rs_all:.2f}")
    if n_clean >= 3:
        k2, b2 = np.polyfit(clean["rate_pp"], clean["vol_lead"], 1)
        xs2 = np.linspace(clean["rate_pp"].min(), clean["rate_pp"].max(), 50)
        ax.plot(xs2, k2 * xs2 + b2, color="#d62728", linestyle="--", linewidth=1.5,
                label=f"тренд, без карантину (нахил {k2:.1f}): "
                      f"n={n_clean}, Пірсон={rp_cl:.2f}, Спірмен={rs_cl:.2f}")

    ax.axhline(0, color="gray", linewidth=0.8)
    ax.axvline(0, color="gray", linewidth=0.8)
    ax.set_xlabel(f"Зміна іпотечної ставки ({rate_name}) за рік, п.п.")
    ax.set_ylabel(f"Зміна реального обсягу угод за рік, % (через {lag} міс.)")
    ax.set_title(f"До 2022 року: ставка ({rate_name}) і обсяг через {lag} міс.")
    ax.grid(alpha=0.3)
    ax.legend(loc="best", fontsize=8)
    fig.tight_layout()
    fig.savefig(out_file, dpi=150)
    plt.close(fig)

    return {"n_all": n_all, "pearson_all": rp_all, "spearman_all": rs_all,
            "n_clean": n_clean, "pearson_clean": rp_cl, "spearman_clean": rs_cl}


if __name__ == "__main__":
    if "PGPASSWORD" not in os.environ:
        sys.exit("Спершу задайте пароль: $env:PGPASSWORD=\"ваш_пароль\"")
    data_all, data_clean = load_data()
    print("Рядків у VIEW_ALL:", len(data_all), "| у VIEW_CLEAN:", len(data_clean))
    frame = build_frame(data_all, data_clean)
    res = make_plot(frame)
    print(f"Збережено {os.path.abspath(OUT_FILE)}")
    for key, val in res.items():
        print(f"  {key}: {val:.3f}" if isinstance(val, float) else f"  {key}: {val}")
import os
import sys

import matplotlib
matplotlib.use("Agg")            # малюємо у файл, без вікна
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from sqlalchemy import create_engine, URL

DB_NAME = "first_nbu_project"
VIEW = "scatter_lag4_before_quarantine"
OUT_FILE = "scatter_lag4_before_quarantine.png"


def load_data():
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
    return pd.read_sql(f"SELECT kr_month, rate_primary_yoy_pp, vol_lead4 FROM {VIEW} ORDER BY kr_month", engine)


def make_plot(df, out_file=OUT_FILE):
    df = df.dropna(subset=["rate_primary_yoy_pp", "vol_lead4"]).copy()
    x = df["rate_primary_yoy_pp"].astype(float)
    y = df["vol_lead4"].astype(float)
    n = len(df)

    r_p = x.corr(y)                       # Пірсон
    r_s = x.rank().corr(y.rank())         # Спірмен = кореляція рангів (scipy не потрібен)

    fig, ax = plt.subplots(figsize=(9, 6.5))
    ax.scatter(x, y, s=60, color="#1f77b4", zorder=3)

    # підписи точок місяцями
    for _, row in df.iterrows():
        label = pd.to_datetime(row["kr_month"]).strftime("%Y-%m")
        ax.annotate(label, (row["rate_primary_yoy_pp"], row["vol_lead4"]),
                    textcoords="offset points", xytext=(5, 5), fontsize=8)

    # лінія тренду (проста лінійна)
    if n >= 3:
        k, b = np.polyfit(x, y, 1)
        xs = np.linspace(x.min(), x.max(), 50)
        ax.plot(xs, k * xs + b, color="#d62728", linestyle="--", linewidth=1.5,
                label=f"лінія тренду (нахил {k:.1f})")
        ax.legend(loc="best")

    ax.axhline(0, color="gray", linewidth=0.8)
    ax.axvline(0, color="gray", linewidth=0.8)
    ax.set_xlabel("Зміна іпотечної ставки за рік, п.п.")
    ax.set_ylabel("Зміна реального обсягу угод за рік, % (через 2 місяці)")
    ax.set_title(f"До 2022 року, З місяцями карантину: n = {n}, "
                 f"Пірсон = {r_p:.2f}, Спірмен = {r_s:.2f}")
    ax.grid(alpha=0.3)
    fig.tight_layout()
    fig.savefig(out_file, dpi=150)
    plt.close(fig)
    return n, r_p, r_s


if __name__ == "__main__":
    if "PGPASSWORD" not in os.environ:
        sys.exit("Спершу задайте пароль: $env:PGPASSWORD=\"ваш_пароль\"")
    data = load_data()
    print("Рядків у view:", len(data))
    n, r_p, r_s = make_plot(data)
    print(f"Збережено {os.path.abspath(OUT_FILE)} (n={n}, Пірсон={r_p:.3f}, Спірмен={r_s:.3f})")
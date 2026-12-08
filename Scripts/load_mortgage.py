import os
import re
import sys

import pandas as pd
from sqlalchemy import create_engine, text, URL

MONTHS = {"січень": 1, "лютий": 2, "березень": 3, "квітень": 4, "травень": 5, "червень": 6,
          "липень": 7, "серпень": 8, "вересень": 9, "жовтень": 10, "листопад": 11, "грудень": 12}

DB_NAME = "first_nbu_project"   # точна назва вашої бази (перевірте: SELECT datname FROM pg_database;)

DEFAULT_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                            "..", "data_raw", "Monthly_survey_on_mortgage_2026.xlsx")


def to_date(value):
    """'вересень 2020' -> 2020-09-01. У файлі трапляється зайвий пробіл (' вересень 2020'), тому strip()."""
    if pd.isna(value):
        return None
    m = re.match(r"^([а-яіїє]+)\s+(\d{4})$", str(value).strip())
    if not m or m.group(1) not in MONTHS:
        return None
    return pd.Timestamp(int(m.group(2)), MONTHS[m.group(1)], 1)


def period_rows(df, start, stop=None):
    rows = []
    for i in range(start, stop if stop is not None else len(df)):
        d = to_date(df.iloc[i, 0])
        if d is not None:
            rows.append((i, d))
    return rows


def parse(path):
    x = pd.ExcelFile(path)
    p1, p2, p3 = [pd.read_excel(path, sheet_name=name, header=None) for name in x.sheet_names[1:4]]

    cols_debt = ["gross_total", "gross_uah", "gross_fx",
                 "reserves_total", "reserves_uah", "reserves_fx",
                 "net_total", "net_uah", "net_fx",
                 "npl_gross_total", "npl_gross_uah", "npl_gross_fx",
                 "npl_reserves_total", "npl_reserves_uah", "npl_reserves_fx",
                 "npl_net_total", "npl_net_uah", "npl_net_fx",
                 "contracts_total", "contracts_uah", "contracts_fx",
                 "npl_contracts_total", "npl_contracts_uah", "npl_contracts_fx"]
    r1 = period_rows(p1, 7)
    debt = pd.DataFrame([p1.iloc[i, 1:25].tolist() for i, _ in r1], columns=cols_debt)
    debt.insert(0, "month", [d for _, d in r1])

    cols_new = ["banks_reporting", "vol_total", "vol_top5", "vol_primary",
                "vol_primary_property_rights", "vol_secondary", "vol_fixed_rate",
                "cnt_total", "cnt_top5", "cnt_primary", "cnt_primary_property_rights",
                "cnt_secondary", "cnt_fixed_rate",
                "rate_primary", "rate_primary_property_rights", "rate_secondary"]
    r2 = period_rows(p2, 9)
    new = pd.DataFrame([p2.iloc[i, 1:17].tolist() for i, _ in r2], columns=cols_new)
    new.insert(0, "month", [d for _, d in r2])

    regions = [str(v).strip() for v in p3.iloc[6, 2:27].tolist()]
    hdr = [i for i in range(len(p3))
           if isinstance(p3.iloc[i, 0], str) and p3.iloc[i, 0].strip().startswith("Нові")
           and "регіон" in p3.iloc[i, 0]]
    if len(hdr) != 2:
        raise ValueError("Не знайдено два блоки (сума і кількість) на аркуші 'Регіональний розріз'")
    ra = period_rows(p3, hdr[0] + 3, hdr[1])
    rb = period_rows(p3, hdr[1] + 3)

    def block(rows):
        out = pd.DataFrame([p3.iloc[i, 1:27].tolist() for i, _ in rows], columns=["total"] + regions)
        out.insert(0, "month", [d for _, d in rows])
        return out

    reg_vol, reg_cnt = block(ra), block(rb)

    for d in (debt, new, reg_vol, reg_cnt):
        for c in d.columns[1:]:
            d[c] = pd.to_numeric(d[c], errors="coerce")
    return debt, new, reg_vol, reg_cnt


def build_tables(path):
    debt, new, rv, rc = parse(path)
    regions = [c for c in rv.columns if c not in ("month", "total")]
    vol = rv.melt(id_vars="month", value_vars=regions, var_name="region", value_name="volume_thousand_uah")
    cnt = rc.melt(id_vars="month", value_vars=regions, var_name="region", value_name="loans_count")
    reg_long = vol.merge(cnt, on=["month", "region"]).sort_values(["month", "region"]).reset_index(drop=True)
    tables = {"mortgage_debt": debt, "mortgage_new": new, "mortgage_regions": reg_long}
    for df in tables.values():
        df["month"] = df["month"].dt.date
    return tables


def load(engine, tables, add_keys=True):
    for name, df in tables.items():
        df.to_sql(name, engine, if_exists="replace", index=False)
        print(f"{name}: {len(df)} рядків")
    if add_keys:
        with engine.begin() as conn:
            conn.execute(text("ALTER TABLE mortgage_debt ADD PRIMARY KEY (month)"))
            conn.execute(text("ALTER TABLE mortgage_new ADD PRIMARY KEY (month)"))
            conn.execute(text("ALTER TABLE mortgage_regions ADD PRIMARY KEY (month, region)"))


if __name__ == "__main__":
    path = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_PATH
    engine = create_engine(URL.create(
        "postgresql+psycopg2",
        username="postgres",
        password=os.environ["PGPASSWORD"],
        host="localhost",
        port=5432,
        database=DB_NAME,
    ), connect_args={"options": "-c lc_messages=C"})   # повідомлення сервера англійською, щоб Python їх читав
    load(engine, build_tables(path))
    print("Готово")
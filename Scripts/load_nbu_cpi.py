import json
import os
import sys
import time

import pandas as pd
import requests
from sqlalchemy import create_engine, text, URL

DB_NAME = "first_nbu_project"
API_URL = "https://bank.gov.ua/NBUStatService/v1/statdirectory/inflation"


def get_month(session, dt):
    url = f"{API_URL}?period=m&date={dt:%Y%m}&json"
    resp = session.get(url, timeout=30)
    if resp.status_code != 200:
        print(f"{dt:%Y-%m}: статус {resp.status_code}, пропускаю")
        return []
    body = resp.content.decode("utf-8-sig").strip()
    if not body:
        return []
    if not body.startswith(("[", "{")):
        # саме так виглядала помилка: сервер віддав HTML-сторінку замість JSON
        raise RuntimeError(f"Відповідь не JSON. Перевірте API_URL.\nURL: {url}\nПочаток відповіді: {body[:200]!r}")
    data = json.loads(body)
    return data if isinstance(data, list) else []


def probe(date_str):
    s = requests.Session()
    s.headers.update({"User-Agent": "Mozilla/5.0"})
    data = get_month(s, pd.to_datetime(date_str, format="%Y%m"))
    df = pd.DataFrame(data)
    print("Рядків:", len(df))
    print("Стовпці:", df.columns.tolist())
    for c in ("mcrd081", "ku", "tzep"):
        if c in df.columns:
            print(f"{c}:", df[c].fillna("<порожньо>").unique().tolist()[:20])
    print(df.head(10).to_string())


def fetch(start_date="201501"):
    start = pd.to_datetime(start_date, format="%Y%m")
    end = pd.Timestamp.today().replace(day=1)
    session = requests.Session()
    session.headers.update({"User-Agent": "Mozilla/5.0"})
    records = []
    for dt in pd.date_range(start=start, end=end, freq="MS"):
        try:
            data = get_month(session, dt)
        except requests.RequestException as e:
            print(f"{dt:%Y-%m}: помилка мережі {e}")
            continue
        if data:
            records.extend(data)
            print(f"Завантажено {dt:%Y-%m}: {len(data)} записів")
        time.sleep(0.05)
    if not records:
        raise RuntimeError("API не повернуло даних.")
    return records


def build_tables(raw):
    df = pd.DataFrame(raw)
    ku_empty = df["ku"].fillna("").astype(str).str.strip() == ""
    mask = (df["mcrd081"] == "Total") & ku_empty
    ukr = df.loc[mask, ["dt", "tzep", "value"]].copy()
    if ukr.empty:
        raise RuntimeError("Фільтр (mcrd081 == 'Total', ku порожнє) нічого не залишив. Запустіть --probe і перевірте значення.")

    pivoted = ukr.pivot_table(index="dt", columns="tzep", values="value", aggfunc="first").reset_index()
    pivoted["month"] = pd.to_datetime(pivoted["dt"].astype(str), format="%Y%m%d").dt.date
    pivoted = pivoted.rename(columns={
        "PCPM_": "inflation_mom",   # до попереднього місяця
        "DTPY_": "inflation_ytd",   # до грудня попереднього року
        "PCCM_": "inflation_yoy",   # до того самого місяця минулого року
    })
    cols = ["month", "inflation_mom", "inflation_ytd", "inflation_yoy"]
    for c in cols[1:]:
        if c not in pivoted.columns:
            pivoted[c] = None
        pivoted[c] = pd.to_numeric(pivoted[c], errors="coerce")
    return {"cpi_ukraine": pivoted[cols].sort_values("month").reset_index(drop=True)}


def load(engine, tables, add_keys=True):
    for name, df in tables.items():
        df.to_sql(name, engine, if_exists="replace", index=False)
        print(f"{name}: {len(df)} рядків")
    if add_keys:
        with engine.begin() as conn:
            conn.execute(text("ALTER TABLE cpi_ukraine ADD PRIMARY KEY (month)"))


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "--probe":
        probe(sys.argv[2] if len(sys.argv) > 2 else "201501")
        sys.exit()
    start_date = sys.argv[1] if len(sys.argv) > 1 else "201501"
    engine = create_engine(URL.create(
        "postgresql+psycopg2", username="postgres", password=os.environ["PGPASSWORD"],
        host="localhost", port=5432, database=DB_NAME,
    ), connect_args={"options": "-c lc_messages=C"})
    load(engine, build_tables(fetch(start_date)))
    print("Готово")
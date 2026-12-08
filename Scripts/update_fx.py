import os
import datetime as dt
import requests
import pandas as pd
from sqlalchemy import create_engine, text, URL

URL_RATE = "https://bank.gov.ua/NBU_Exchange/exchange_site?start={start}&end={end}&valcode={cur}&sort=exchangedate&order=desc&json"

engine = create_engine(
    URL.create(
        "postgresql+psycopg2",
        username="postgres",
        password=os.environ["PGPASSWORD"],
        host="localhost",
        port=5432,
        database="first_nbu_project",
    )
)

def fetch(cur, start, end):
    url = URL_RATE.format(
        start=start.strftime("%Y%m%d"),
        end=end.strftime("%Y%m%d"),
        cur=cur,
    )
    r = requests.get(url, timeout=30)
    r.raise_for_status()
    return pd.DataFrame(r.json())

with engine.begin() as conn:
    conn.execute(text("""
        CREATE TABLE IF NOT EXISTS fx_rates (
            exchangedate DATE NOT NULL,
            cc TEXT NOT NULL,
            rate NUMERIC(14,4) NOT NULL,
            units INTEGER,
            PRIMARY KEY (exchangedate, cc)
        )
    """))

today = dt.date.today()

for cur in ["USD", "EUR"]:
    with engine.begin() as conn:
        last = conn.execute(
            text("SELECT MAX(exchangedate) FROM fx_rates WHERE cc = :cc"),
            {"cc": cur},
        ).scalar()

    start = last - dt.timedelta(days=7) if last else dt.date(2016, 1, 1)

    year = start.year
    while True:
        s = max(start, dt.date(year, 1, 1))
        e = min(today, dt.date(year, 12, 31))
        if s > e:
            break
        df = fetch(cur, s, e)
        print(cur, s, e, len(df), "рядків")
        if not df.empty:
            df["exchangedate"] = pd.to_datetime(
                df["exchangedate"].str.strip(), format="%d.%m.%Y"
            ).dt.date
            rows = df[["exchangedate", "cc", "rate", "units"]].to_dict("records")
            with engine.begin() as conn:
                conn.execute(text("""
                    INSERT INTO fx_rates (exchangedate, cc, rate, units)
                    VALUES (:exchangedate, :cc, :rate, :units)
                    ON CONFLICT (exchangedate, cc)
                    DO UPDATE SET rate = EXCLUDED.rate, units = EXCLUDED.units
                """), rows)
        year += 1

print("Готово")
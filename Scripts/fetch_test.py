import os
import requests
import pandas as pd

URL = "https://bank.gov.ua/NBU_Exchange/exchange_site?start={start}&end={end}&valcode={cur}&sort=exchangedate&order=desc&json"

def fetch(cur, start, end):
    r = requests.get(URL.format(start=start, end=end, cur=cur), timeout=30)
    r.raise_for_status()
    return pd.DataFrame(r.json())

parts = []
for cur in ["usd", "eur"]:
    for year in range(2016, 2027):
        start = f"{year}0101"
        end = f"{year}1231" if year < 2026 else "20261126"
        df = fetch(cur, start, end)
        print(cur, year, len(df), "рядків")
        parts.append(df)

fx = pd.concat(parts, ignore_index=True)
fx["exchangedate"] = pd.to_datetime(fx["exchangedate"].str.strip(), format="%d.%m.%Y", errors="coerce")
fx["calcdate"] = pd.to_datetime(fx["calcdate"].str.strip(), format="%d.%m.%Y", errors="coerce")
print("Порожніх calcdate:", fx["calcdate"].isna().sum())
fx = fx[["exchangedate", "cc", "rate", "units", "rate_per_unit", "calcdate", "special"]]

out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data_raw", "fx_rates.csv")
os.makedirs(os.path.dirname(out), exist_ok=True)
fx.to_csv(out, index=False)

print("Готово. Усього рядків:", len(fx))
print(fx.dtypes)
import os
import time
import datetime as dt
import requests
import pandas as pd

URL = "https://bank.gov.ua/NBUStatService/v1/statdirectory/key?date={d}&json"
START = dt.date(2016, 1, 1)   # для першого тесту; потім змініть на 2016-01-01

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data_raw", "key_rate_raw.csv")
os.makedirs(os.path.dirname(OUT), exist_ok=True)

def save(rows):
    pd.DataFrame(rows).to_csv(OUT, index=False)

rows = []
start = START

# якщо файл уже є, продовжуємо з місця зупинки
if os.path.exists(OUT):
    old = pd.read_csv(OUT)
    if not old.empty:
        old["report_date"] = pd.to_datetime(old["report_date"]).dt.date
        rows = old.to_dict("records")
        start = old["report_date"].max() + dt.timedelta(days=1)

today = dt.date.today()
day = start
n_ok = n_empty = n_err = 0

while day <= today:
    url = URL.format(d=day.strftime("%Y%m%d"))
    for attempt in range(3):
        try:
            r = requests.get(url, timeout=30)
            if r.status_code == 200:
                data = r.json()
                if isinstance(data, list) and data:
                    for row in data:
                        row["report_date"] = day
                    rows.extend(data)
                    n_ok += 1
                else:
                    n_empty += 1
                break
            print(day, "статус", r.status_code)
        except Exception as e:
            print(day, "помилка:", e)
        time.sleep(1)
    else:
        n_err += 1

    if (day - start).days % 100 == 0:
        print("...", day, "| з даними:", n_ok, "| порожніх:", n_empty, "| помилок:", n_err)
        save(rows)

    time.sleep(0.2)
    day += dt.timedelta(days=1)

save(rows)
df = pd.DataFrame(rows)
print("Готово. Рядків:", len(df))
print("Днів з даними:", n_ok, "| порожніх:", n_empty, "| помилок:", n_err)
print(df.columns.tolist())
print(df.head(10))
print(df.dtypes)
import os
import pandas as pd
from sqlalchemy import create_engine, URL

engine = create_engine(
    URL.create(
        "postgresql+psycopg2",
        username="postgres",
        password=os.environ["PGPASSWORD"],
        host="localhost",
        port=5432,
        database="first_nbu_project",
    ),
    connect_args={"options": "-c lc_messages=C"},
)

path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data_raw", "key_rate_raw.csv")
df = pd.read_csv(path)

df.columns = df.columns.str.strip().str.lower()      # без зайвих пробілів і великих літер
df["report_date"] = pd.to_datetime(df["report_date"]).dt.date

print(df.shape)
print(df.columns.tolist())
print(df.head())

df.to_sql("key_rate_raw", engine, if_exists="replace", index=False)
print("Завантажено")
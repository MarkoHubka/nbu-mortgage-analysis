import requests
import pandas as pd

url = "https://bank.gov.ua/NBUStatService/v1/statdirectory/key?date=20240101&json"

r = requests.get(url, timeout=30)
r.raise_for_status()
data = r.json()

print(data)               # сирий JSON, щоб бачити структуру
df = pd.DataFrame(data)
print(df.shape)
print(df.columns.tolist())
print(df.head(10))
print(df.dtypes)
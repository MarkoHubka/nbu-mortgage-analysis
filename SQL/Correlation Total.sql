/*
Correlation_total_exploratory.sql
ПРОБНИЙ (дослідницький) аналіз: ставка по іпотеці на первинному ринку
(YoY, п.п.) vs РЕАЛЬНИЙ ЗАГАЛЬНИЙ обсяг іпотеки (первинка + вторинка, YoY, %).

Це перший етап роботи. Основні висновки проєкту спираються на
03_correlation_primary.sql та 04_correlation_secondary.sql
(ставка і обсяг одного ринку). Цей файл показує, як ми прийшли до
рішення виключати карантинні місяці.

Залежить від: macro_monthly (див. 01_views_macro_monthly.sql)
Створює view: scatter_total_lag4_all, scatter_total_lag2_without_quarantine
*/



-- 1. Пробний view (лаг 4, усі місяці, без жодного виключення)
--    У висновках не використовується.
CREATE OR REPLACE VIEW scatter_total_lag4_all AS
(
WITH CTE_1 AS (
    SELECT *
          ,ROUND((real_vol_total / NULLIF(LAG(real_vol_total, 12) OVER (ORDER BY kr_month), 0) - 1) * 100, 1) AS real_vol_yoy_pct
          ,rate_primary - LAG(rate_primary, 12) OVER (ORDER BY kr_month) AS rate_primary_yoy_pp
          ,CASE WHEN kr_month < '2022-03-01' THEN 'Before_2022' ELSE 'After_2022' END AS period
    FROM macro_monthly
),
CTE_2 AS (
    SELECT *
          ,LEAD(real_vol_yoy_pct, 4) OVER (PARTITION BY period ORDER BY kr_month) AS vol_lead4
    FROM CTE_1
)
SELECT kr_month
      ,rate_primary_yoy_pp
      ,vol_lead4
FROM CTE_2
WHERE period = 'Before_2022' AND real_vol_yoy_pct IS NOT NULL AND vol_lead4 IS NOT NULL
)
;



-- 2. Автокореляція YoY обсягу (перевірка інерційності ряду)
WITH CTE_1 AS (
    SELECT *
          ,ROUND((real_vol_total / NULLIF(LAG(real_vol_total, 12) OVER (ORDER BY kr_month), 0) - 1) * 100, 1) AS real_vol_yoy_pct
          ,CASE WHEN kr_month < '2022-03-01' THEN 'Before_2022' ELSE 'After_2022' END AS period
    FROM macro_monthly
),
CTE_2 AS (
    SELECT period
          ,real_vol_yoy_pct
          ,LAG(real_vol_yoy_pct, 1)  OVER (PARTITION BY period ORDER BY kr_month) AS x_lag1
          ,LAG(real_vol_yoy_pct, 3)  OVER (PARTITION BY period ORDER BY kr_month) AS x_lag3
          ,LAG(real_vol_yoy_pct, 6)  OVER (PARTITION BY period ORDER BY kr_month) AS x_lag6
          ,LAG(real_vol_yoy_pct, 12) OVER (PARTITION BY period ORDER BY kr_month) AS x_lag12
    FROM CTE_1
)
SELECT period
      ,ROUND(CORR(real_vol_yoy_pct, x_lag1 )::numeric, 3) AS aut_corr_x_lag1
      ,ROUND(CORR(real_vol_yoy_pct, x_lag3 )::numeric, 3) AS aut_corr_x_lag3
      ,ROUND(CORR(real_vol_yoy_pct, x_lag6 )::numeric, 3) AS aut_corr_x_lag6
      ,ROUND(CORR(real_vol_yoy_pct, x_lag12)::numeric, 3) AS aut_corr_x_lag12
      ,COUNT(*) FILTER (WHERE real_vol_yoy_pct IS NOT NULL AND x_lag1  IS NOT NULL) AS n_lag1
      ,COUNT(*) FILTER (WHERE real_vol_yoy_pct IS NOT NULL AND x_lag6  IS NOT NULL) AS n_lag6
      ,COUNT(*) FILTER (WHERE real_vol_yoy_pct IS NOT NULL AND x_lag12 IS NOT NULL) AS n_lag12
FROM CTE_2
GROUP BY period
ORDER BY period
;



-- 3. Автокореляція YoY ставки (первинка)
WITH CTE_1 AS (
    SELECT *
          ,rate_primary - LAG(rate_primary, 12) OVER (ORDER BY kr_month) AS rate_primary_yoy_pp
          ,CASE WHEN kr_month < '2022-03-01' THEN 'Before_2022' ELSE 'After_2022' END AS period
    FROM macro_monthly
),
CTE_2 AS (
    SELECT period
          ,rate_primary_yoy_pp
          ,LAG(rate_primary_yoy_pp, 1)  OVER (PARTITION BY period ORDER BY kr_month) AS x_lag1
          ,LAG(rate_primary_yoy_pp, 3)  OVER (PARTITION BY period ORDER BY kr_month) AS x_lag3
          ,LAG(rate_primary_yoy_pp, 6)  OVER (PARTITION BY period ORDER BY kr_month) AS x_lag6
          ,LAG(rate_primary_yoy_pp, 12) OVER (PARTITION BY period ORDER BY kr_month) AS x_lag12
    FROM CTE_1
)
SELECT period
      ,ROUND(CORR(rate_primary_yoy_pp, x_lag1 )::numeric, 3) AS aut_corr_x_lag1
      ,ROUND(CORR(rate_primary_yoy_pp, x_lag3 )::numeric, 3) AS aut_corr_x_lag3
      ,ROUND(CORR(rate_primary_yoy_pp, x_lag6 )::numeric, 3) AS aut_corr_x_lag6
      ,ROUND(CORR(rate_primary_yoy_pp, x_lag12)::numeric, 3) AS aut_corr_x_lag12
      ,COUNT(*) FILTER (WHERE rate_primary_yoy_pp IS NOT NULL AND x_lag1  IS NOT NULL) AS n_lag1
      ,COUNT(*) FILTER (WHERE rate_primary_yoy_pp IS NOT NULL AND x_lag6  IS NOT NULL) AS n_lag6
      ,COUNT(*) FILTER (WHERE rate_primary_yoy_pp IS NOT NULL AND x_lag12 IS NOT NULL) AS n_lag12
FROM CTE_2
GROUP BY period
ORDER BY period
;
-- Висновок: YoY ставки та YoY обсягу досить інерційні ряди (сусідні місяці схожі), тому ефективна кількість незалежних спостережень менша за n.
-- Крім того, шок пандемії вплинув на обидва показники одразу, тож кореляція на всіх місяцях може бути спотворена. Далі виключаємо карантинні місяці.



-- 4. Кореляція без карантинних місяців, лаги 0-12
--    Виключено: карантин 2020-04..06 і 2021-04..06.
--    УВАГА: війна 2022-03..09 тут НЕ виключена, тому період After_2022 містить ці місяці і має лише орієнтовне значення.
--    Для періоду Before_2022 (до 2022-03) це не важливо.
WITH CTE_1 AS (
    SELECT *
          ,ROUND((real_vol_total / NULLIF(LAG(real_vol_total, 12) OVER (ORDER BY kr_month), 0) - 1) * 100, 1) AS real_vol_yoy_pct
          ,rate_primary - LAG(rate_primary, 12) OVER (ORDER BY kr_month) AS rate_primary_yoy_pp
          ,CASE WHEN kr_month < '2022-03-01' THEN 'Before_2022' ELSE 'After_2022' END AS period
    FROM macro_monthly
),
CTE_Clean AS (
    SELECT *
          ,CASE WHEN kr_month BETWEEN '2020-04-01' AND '2020-06-01'
                  OR kr_month BETWEEN '2021-04-01' AND '2021-06-01'
                THEN NULL ELSE real_vol_yoy_pct END AS vol_clean
          ,CASE WHEN kr_month BETWEEN '2020-04-01' AND '2020-06-01'
                  OR kr_month BETWEEN '2021-04-01' AND '2021-06-01'
                THEN NULL ELSE rate_primary_yoy_pp END AS rate_clean
    FROM CTE_1
),
CTE_2 AS (
    SELECT *
          ,vol_clean                                                          AS vol_lead0
          ,LEAD(vol_clean, 1)  OVER (PARTITION BY period ORDER BY kr_month)   AS vol_lead1
          ,LEAD(vol_clean, 2)  OVER (PARTITION BY period ORDER BY kr_month)   AS vol_lead2
          ,LEAD(vol_clean, 3)  OVER (PARTITION BY period ORDER BY kr_month)   AS vol_lead3
          ,LEAD(vol_clean, 4)  OVER (PARTITION BY period ORDER BY kr_month)   AS vol_lead4
          ,LEAD(vol_clean, 5)  OVER (PARTITION BY period ORDER BY kr_month)   AS vol_lead5
          ,LEAD(vol_clean, 6)  OVER (PARTITION BY period ORDER BY kr_month)   AS vol_lead6
          ,LEAD(vol_clean, 7)  OVER (PARTITION BY period ORDER BY kr_month)   AS vol_lead7
          ,LEAD(vol_clean, 8)  OVER (PARTITION BY period ORDER BY kr_month)   AS vol_lead8
          ,LEAD(vol_clean, 9)  OVER (PARTITION BY period ORDER BY kr_month)   AS vol_lead9
          ,LEAD(vol_clean, 10) OVER (PARTITION BY period ORDER BY kr_month)   AS vol_lead10
          ,LEAD(vol_clean, 11) OVER (PARTITION BY period ORDER BY kr_month)   AS vol_lead11
          ,LEAD(vol_clean, 12) OVER (PARTITION BY period ORDER BY kr_month)   AS vol_lead12
    FROM CTE_Clean
)
SELECT period
      ,ROUND(CORR(rate_clean, vol_lead0 )::numeric, 3) AS corr_lag0
      ,ROUND(CORR(rate_clean, vol_lead1 )::numeric, 3) AS corr_lag1
      ,ROUND(CORR(rate_clean, vol_lead2 )::numeric, 3) AS corr_lag2
      ,ROUND(CORR(rate_clean, vol_lead3 )::numeric, 3) AS corr_lag3
      ,ROUND(CORR(rate_clean, vol_lead4 )::numeric, 3) AS corr_lag4
      ,ROUND(CORR(rate_clean, vol_lead5 )::numeric, 3) AS corr_lag5
      ,ROUND(CORR(rate_clean, vol_lead6 )::numeric, 3) AS corr_lag6
      ,ROUND(CORR(rate_clean, vol_lead7 )::numeric, 3) AS corr_lag7
      ,ROUND(CORR(rate_clean, vol_lead8 )::numeric, 3) AS corr_lag8
      ,ROUND(CORR(rate_clean, vol_lead9 )::numeric, 3) AS corr_lag9
      ,ROUND(CORR(rate_clean, vol_lead10)::numeric, 3) AS corr_lag10
      ,ROUND(CORR(rate_clean, vol_lead11)::numeric, 3) AS corr_lag11
      ,ROUND(CORR(rate_clean, vol_lead12)::numeric, 3) AS corr_lag12
      ,COUNT(*) FILTER (WHERE rate_clean IS NOT NULL AND vol_lead0  IS NOT NULL) AS n_lag0
      ,COUNT(*) FILTER (WHERE rate_clean IS NOT NULL AND vol_lead6  IS NOT NULL) AS n_lag6
      ,COUNT(*) FILTER (WHERE rate_clean IS NOT NULL AND vol_lead12 IS NOT NULL) AS n_lag12
      ,COUNT(*) FILTER (WHERE rate_clean IS NOT NULL AND vol_lead2  IS NOT NULL) AS n_lag2
      ,COUNT(*) FILTER (WHERE rate_clean IS NOT NULL AND vol_lead3  IS NOT NULL) AS n_lag3
FROM CTE_2
GROUP BY period
ORDER BY period
;
-- Результат (Before_2022): кореляція від'ємна на лагах 0-3
-- (r = -0.48; -0.34; -0.74; -0.68), максимум за модулем на лагу 2;
-- з лагу 4 зв'язок близький до нуля. Вибірка мала (n = 11-21 залежно від
-- лагу), ряди інерційні, тому точний лаг визначити не можна.
-- After_2022: стабільної закономірності немає (знак змінюється між лагами).



-- 5. View для scatter-графіка: лаг 2, без карантину, до 2022

CREATE OR REPLACE VIEW scatter_total_lag2_without_quarantine AS
(
WITH CTE_1 AS (
    SELECT *
          ,ROUND((real_vol_total / NULLIF(LAG(real_vol_total, 12) OVER (ORDER BY kr_month), 0) - 1) * 100, 1) AS real_vol_yoy_pct
          ,rate_primary - LAG(rate_primary, 12) OVER (ORDER BY kr_month) AS rate_primary_yoy_pp
          ,CASE WHEN kr_month < '2022-03-01' THEN 'Before_2022' ELSE 'After_2022' END AS period
    FROM macro_monthly
),
CTE_Clean AS (
    SELECT *
          ,CASE WHEN kr_month BETWEEN '2020-04-01' AND '2020-06-01'
                  OR kr_month BETWEEN '2021-04-01' AND '2021-06-01'
                THEN NULL ELSE real_vol_yoy_pct END AS vol_clean
          ,CASE WHEN kr_month BETWEEN '2020-04-01' AND '2020-06-01'
                  OR kr_month BETWEEN '2021-04-01' AND '2021-06-01'
                THEN NULL ELSE rate_primary_yoy_pp END AS rate_clean
    FROM CTE_1
),
CTE_2 AS (
    SELECT *
          ,LEAD(vol_clean, 2) OVER (PARTITION BY period ORDER BY kr_month) AS vol_lead2
    FROM CTE_Clean
)
SELECT kr_month
      ,rate_clean
      ,vol_lead2
FROM CTE_2
WHERE period = 'Before_2022' AND rate_clean IS NOT NULL AND vol_lead2 IS NOT NULL
)
;

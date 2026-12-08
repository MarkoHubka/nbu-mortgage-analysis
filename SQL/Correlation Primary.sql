--Кореляція для первинки з карантинними місяцями
WITH CTE_1 AS (
    SELECT *
          ,ROUND((real_vol_primary / NULLIF(LAG(real_vol_primary, 12) OVER (ORDER BY kr_month), 0) - 1) * 100, 1) AS real_vol_primary_yoy_pct
          ,rate_primary   - LAG(rate_primary, 12)   OVER (ORDER BY kr_month) AS rate_primary_yoy_pp
          ,rate_secondary - LAG(rate_secondary, 12) OVER (ORDER BY kr_month) AS rate_secondary_yoy_pp
		  ,CASE WHEN kr_month < '2022-03-01' THEN 'Before_2022' ELSE 'After_2022' END AS period
    FROM macro_monthly
),
CTE_Clean AS
(
	SELECT *
		,CASE WHEN kr_month BETWEEN '2022-03-01' AND '2022-09-01' THEN NULL ELSE real_vol_primary_yoy_pct END AS vol_clean
		,CASE WHEN kr_month BETWEEN '2022-03-01' AND '2022-09-01' Then NULL ELSE rate_primary_yoy_pp END AS rate_clean
	FROM CTE_1
),
CTE_2 AS (
    SELECT *
			,vol_clean   		  											     AS vol_lead0
	        ,LEAD(vol_clean, 1)  over(partition by period ORDER BY kr_month)     AS vol_lead1
	        ,LEAD(vol_clean, 2)  over(partition by period ORDER BY kr_month)     AS vol_lead2
	        ,LEAD(vol_clean, 3)  over(partition by period ORDER BY kr_month)     AS vol_lead3
	        ,LEAD(vol_clean, 4)  over(partition by period ORDER BY kr_month)     AS vol_lead4
	        ,LEAD(vol_clean, 5)  over(partition by period ORDER BY kr_month)     AS vol_lead5
	        ,LEAD(vol_clean, 6)  over(partition by period ORDER BY kr_month)     AS vol_lead6
			,LEAD(vol_clean, 7)  over(partition by period ORDER BY kr_month)     AS vol_lead7
			,LEAD(vol_clean, 8)  over(partition by period ORDER BY kr_month)     AS vol_lead8
			,LEAD(vol_clean, 9)  over(partition by period ORDER BY kr_month)     AS vol_lead9
			,LEAD(vol_clean, 10) over(partition by period ORDER BY kr_month)     AS vol_lead10
			,LEAD(vol_clean, 11) over(partition by period ORDER BY kr_month)     AS vol_lead11
			,LEAD(vol_clean, 12) over(partition by period ORDER BY kr_month)     AS vol_lead12
    FROM CTE_Clean
)
SELECT period
      ,ROUND(CORR(rate_clean, vol_lead0)::numeric, 3) AS corr_lag0
      ,ROUND(CORR(rate_clean, vol_lead1)::numeric, 3) AS corr_lag1
      ,ROUND(CORR(rate_clean, vol_lead2)::numeric, 3) AS corr_lag2
      ,ROUND(CORR(rate_clean, vol_lead3)::numeric, 3) AS corr_lag3
      ,ROUND(CORR(rate_clean, vol_lead4)::numeric, 3) AS corr_lag4
      ,ROUND(CORR(rate_clean, vol_lead5)::numeric, 3) AS corr_lag5
      ,ROUND(CORR(rate_clean, vol_lead6)::numeric, 3) AS corr_lag6
	  ,ROUND(CORR(rate_clean, vol_lead7)::numeric, 3) AS corr_lag7
      ,ROUND(CORR(rate_clean, vol_lead8)::numeric, 3) AS corr_lag8
      ,ROUND(CORR(rate_clean, vol_lead9)::numeric, 3) AS corr_lag9
      ,ROUND(CORR(rate_clean, vol_lead10)::numeric, 3) AS corr_lag10
      ,ROUND(CORR(rate_clean, vol_lead11)::numeric, 3) AS corr_lag11
      ,ROUND(CORR(rate_clean, vol_lead12)::numeric, 3) AS corr_lag12
      ,COUNT(*) FILTER (WHERE rate_clean IS NOT NULL AND vol_lead0 IS NOT NULL) AS n_lag0
      ,COUNT(*) FILTER (WHERE rate_clean IS NOT NULL AND vol_lead6 IS NOT NULL) AS n_lag6
	  ,COUNT(*) FILTER (WHERE rate_clean IS NOT NULL AND vol_lead12 IS NOT NULL)AS n_lag12
FROM CTE_2
GROUP BY period
ORDER BY period

;

 SELECT real_vol_primary
 	,real_vol_secondary 
	,kr_month
    FROM macro_monthly
	WHERE real_vol_primary = 0 
	or real_vol_primary is null
	or real_vol_secondary = 0 
	or real_vol_secondary is null
	ORDER BY kr_month
;
--Кореляція для первинки без карантинних місяців

WITH CTE_1 AS (
    SELECT *
          ,ROUND((real_vol_primary / NULLIF(LAG(real_vol_primary, 12) OVER (ORDER BY kr_month), 0) - 1) * 100, 1) AS real_vol_primary_yoy_pct
          ,rate_primary   - LAG(rate_primary, 12)   OVER (ORDER BY kr_month) AS rate_primary_yoy_pp
          ,rate_secondary - LAG(rate_secondary, 12) OVER (ORDER BY kr_month) AS rate_secondary_yoy_pp
		  ,CASE WHEN kr_month < '2022-03-01' THEN 'Before_2022' ELSE 'After_2022' END AS period
    FROM macro_monthly
),
CTE_Clean AS
(
	SELECT *
		,CASE WHEN kr_month BETWEEN '2022-03-01' AND '2022-09-01' OR kr_month BETWEEN '2021-04-01' AND '2021-06-01' OR kr_month BETWEEN '2020-04-01' AND '2020-06-01' OR kr_month BETWEEN '2021-04-01' AND '2021-06-01' THEN NULL ELSE real_vol_primary_yoy_pct END AS vol_clean
		,CASE WHEN kr_month BETWEEN '2022-03-01' AND '2022-09-01' OR kr_month BETWEEN '2021-04-01' AND '2021-06-01' OR kr_month BETWEEN '2020-04-01' AND '2020-06-01' OR kr_month BETWEEN '2021-04-01' AND '2021-06-01'Then NULL ELSE rate_primary_yoy_pp END AS rate_clean
	FROM CTE_1
),
CTE_2 AS (
    SELECT *
			,vol_clean   		  											     AS vol_lead0
	        ,LEAD(vol_clean, 1)  over(partition by period ORDER BY kr_month)     AS vol_lead1
	        ,LEAD(vol_clean, 2)  over(partition by period ORDER BY kr_month)     AS vol_lead2
	        ,LEAD(vol_clean, 3)  over(partition by period ORDER BY kr_month)     AS vol_lead3
	        ,LEAD(vol_clean, 4)  over(partition by period ORDER BY kr_month)     AS vol_lead4
	        ,LEAD(vol_clean, 5)  over(partition by period ORDER BY kr_month)     AS vol_lead5
	        ,LEAD(vol_clean, 6)  over(partition by period ORDER BY kr_month)     AS vol_lead6
			,LEAD(vol_clean, 7)  over(partition by period ORDER BY kr_month)     AS vol_lead7
			,LEAD(vol_clean, 8)  over(partition by period ORDER BY kr_month)     AS vol_lead8
			,LEAD(vol_clean, 9)  over(partition by period ORDER BY kr_month)     AS vol_lead9
			,LEAD(vol_clean, 10) over(partition by period ORDER BY kr_month)     AS vol_lead10
			,LEAD(vol_clean, 11) over(partition by period ORDER BY kr_month)     AS vol_lead11
			,LEAD(vol_clean, 12) over(partition by period ORDER BY kr_month)     AS vol_lead12
    FROM CTE_Clean
)
SELECT period
      ,ROUND(CORR(rate_clean, vol_lead0)::numeric, 3) AS corr_lag0
      ,ROUND(CORR(rate_clean, vol_lead1)::numeric, 3) AS corr_lag1
      ,ROUND(CORR(rate_clean, vol_lead2)::numeric, 3) AS corr_lag2
      ,ROUND(CORR(rate_clean, vol_lead3)::numeric, 3) AS corr_lag3
      ,ROUND(CORR(rate_clean, vol_lead4)::numeric, 3) AS corr_lag4
      ,ROUND(CORR(rate_clean, vol_lead5)::numeric, 3) AS corr_lag5
      ,ROUND(CORR(rate_clean, vol_lead6)::numeric, 3) AS corr_lag6
	  ,ROUND(CORR(rate_clean, vol_lead7)::numeric, 3) AS corr_lag7
      ,ROUND(CORR(rate_clean, vol_lead8)::numeric, 3) AS corr_lag8
      ,ROUND(CORR(rate_clean, vol_lead9)::numeric, 3) AS corr_lag9
      ,ROUND(CORR(rate_clean, vol_lead10)::numeric, 3) AS corr_lag10
      ,ROUND(CORR(rate_clean, vol_lead11)::numeric, 3) AS corr_lag11
      ,ROUND(CORR(rate_clean, vol_lead12)::numeric, 3) AS corr_lag12
      ,COUNT(*) FILTER (WHERE rate_clean IS NOT NULL AND vol_lead0 IS NOT NULL) AS n_lag0
      ,COUNT(*) FILTER (WHERE rate_clean IS NOT NULL AND vol_lead6 IS NOT NULL) AS n_lag6
	  ,COUNT(*) FILTER (WHERE rate_clean IS NOT NULL AND vol_lead12 IS NOT NULL)AS n_lag12
FROM CTE_2
GROUP BY period
ORDER BY period

;

--Кореляція для первинки з карантинними місяцями
Create view scatter_lag3_primary as
(
WITH CTE_1 AS (
    SELECT *
          ,ROUND((real_vol_primary / NULLIF(LAG(real_vol_primary, 12) OVER (ORDER BY kr_month), 0) - 1) * 100, 1) AS real_vol_primary_yoy_pct
          ,rate_primary   - LAG(rate_primary, 12)   OVER (ORDER BY kr_month) AS rate_primary_yoy_pp
          ,rate_secondary - LAG(rate_secondary, 12) OVER (ORDER BY kr_month) AS rate_secondary_yoy_pp
		  ,CASE WHEN kr_month < '2022-03-01' THEN 'Before_2022' ELSE 'After_2022' END AS period
    FROM macro_monthly
),
CTE_Clean AS
(
	SELECT *
		,CASE WHEN kr_month BETWEEN '2022-03-01' AND '2022-09-01' THEN NULL ELSE real_vol_primary_yoy_pct END AS vol_clean
		,CASE WHEN kr_month BETWEEN '2022-03-01' AND '2022-09-01' Then NULL ELSE rate_primary_yoy_pp END AS rate_clean
	FROM CTE_1
),
CTE_2 AS (
    SELECT *
			,vol_clean   		  											     AS vol_lead0
	        ,LEAD(vol_clean, 1)  over(partition by period ORDER BY kr_month)     AS vol_lead1
	        ,LEAD(vol_clean, 2)  over(partition by period ORDER BY kr_month)     AS vol_lead2
	        ,LEAD(vol_clean, 3)  over(partition by period ORDER BY kr_month)     AS vol_lead3
	        ,LEAD(vol_clean, 4)  over(partition by period ORDER BY kr_month)     AS vol_lead4
	        ,LEAD(vol_clean, 5)  over(partition by period ORDER BY kr_month)     AS vol_lead5
	        ,LEAD(vol_clean, 6)  over(partition by period ORDER BY kr_month)     AS vol_lead6
			,LEAD(vol_clean, 7)  over(partition by period ORDER BY kr_month)     AS vol_lead7
			,LEAD(vol_clean, 8)  over(partition by period ORDER BY kr_month)     AS vol_lead8
			,LEAD(vol_clean, 9)  over(partition by period ORDER BY kr_month)     AS vol_lead9
			,LEAD(vol_clean, 10) over(partition by period ORDER BY kr_month)     AS vol_lead10
			,LEAD(vol_clean, 11) over(partition by period ORDER BY kr_month)     AS vol_lead11
			,LEAD(vol_clean, 12) over(partition by period ORDER BY kr_month)     AS vol_lead12
    FROM CTE_Clean
)
SELECT kr_month
	,rate_clean
	,vol_lead3
FROM CTE_2
WHERE period = 'Before_2022'  AND rate_clean IS NOT NULL AND vol_lead3  IS NOT NULL
)
;


 SELECT real_vol_primary
 	,real_vol_secondary 
	,kr_month
    FROM macro_monthly
	WHERE real_vol_primary = 0 
	or real_vol_primary is null
	or real_vol_secondary = 0 
	or real_vol_secondary is null
	ORDER BY kr_month
;
--Кореляція для первинки без карантинних місяців
Create view scatter_lag3_without_quarantine as 
(
WITH CTE_1 AS (
    SELECT *
          ,ROUND((real_vol_primary / NULLIF(LAG(real_vol_primary, 12) OVER (ORDER BY kr_month), 0) - 1) * 100, 1) AS real_vol_primary_yoy_pct
          ,rate_primary   - LAG(rate_primary, 12)   OVER (ORDER BY kr_month) AS rate_primary_yoy_pp
          ,rate_secondary - LAG(rate_secondary, 12) OVER (ORDER BY kr_month) AS rate_secondary_yoy_pp
		  ,CASE WHEN kr_month < '2022-03-01' THEN 'Before_2022' ELSE 'After_2022' END AS period
    FROM macro_monthly
),
CTE_Clean AS
(
	SELECT *
		,CASE WHEN kr_month BETWEEN '2022-03-01' AND '2022-09-01' OR kr_month BETWEEN '2021-04-01' AND '2021-06-01' OR kr_month BETWEEN '2020-04-01' AND '2020-06-01' OR kr_month BETWEEN '2021-04-01' AND '2021-06-01' THEN NULL ELSE real_vol_primary_yoy_pct END AS vol_clean
		,CASE WHEN kr_month BETWEEN '2022-03-01' AND '2022-09-01' OR kr_month BETWEEN '2021-04-01' AND '2021-06-01' OR kr_month BETWEEN '2020-04-01' AND '2020-06-01' OR kr_month BETWEEN '2021-04-01' AND '2021-06-01'Then NULL ELSE rate_primary_yoy_pp END AS rate_clean
	FROM CTE_1
),
CTE_2 AS (
    SELECT *
			,vol_clean   		  											     AS vol_lead0
	        ,LEAD(vol_clean, 1)  over(partition by period ORDER BY kr_month)     AS vol_lead1
	        ,LEAD(vol_clean, 2)  over(partition by period ORDER BY kr_month)     AS vol_lead2
	        ,LEAD(vol_clean, 3)  over(partition by period ORDER BY kr_month)     AS vol_lead3
	        ,LEAD(vol_clean, 4)  over(partition by period ORDER BY kr_month)     AS vol_lead4
	        ,LEAD(vol_clean, 5)  over(partition by period ORDER BY kr_month)     AS vol_lead5
	        ,LEAD(vol_clean, 6)  over(partition by period ORDER BY kr_month)     AS vol_lead6
			,LEAD(vol_clean, 7)  over(partition by period ORDER BY kr_month)     AS vol_lead7
			,LEAD(vol_clean, 8)  over(partition by period ORDER BY kr_month)     AS vol_lead8
			,LEAD(vol_clean, 9)  over(partition by period ORDER BY kr_month)     AS vol_lead9
			,LEAD(vol_clean, 10) over(partition by period ORDER BY kr_month)     AS vol_lead10
			,LEAD(vol_clean, 11) over(partition by period ORDER BY kr_month)     AS vol_lead11
			,LEAD(vol_clean, 12) over(partition by period ORDER BY kr_month)     AS vol_lead12
    FROM CTE_Clean
)
SELECT kr_month
	,rate_clean
	,vol_lead3
FROM CTE_2
WHERE period = 'Before_2022'  AND rate_clean IS NOT NULL AND vol_lead3  IS NOT NULL
)
;
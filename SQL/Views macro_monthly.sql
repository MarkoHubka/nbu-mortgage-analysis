CREATE VIEW Key_monthly AS 
(
	SELECT date_trunc('month', report_date)::date AS kr_month
		,ROUND(AVG(value)::numeric,3) as avg_month_rate_value
	FROM key_rate_raw
	WHERE txten = 'Rate on overnight loans of the NBU' 
			and report_date >= '2018.12.01'
	GROUP BY 1
)
;
CREATE VIEW FX_monthly AS 
(
	SELECT 	cc
			,ROUND(AVG(rate/units),2) as USD_rate_avg
			,date_trunc('month', exchangedate)::date AS fx_month
	FROM fx_rates
	WHERE cc = 'USD' and exchangedate >= '2018.12.01'
	GROUP BY 3,1
);
CREATE VIEW CPI_monthly AS 
(
	SELECT month as cpi_month
			,inflation_mom
			,EXP(SUM(LN(1 + inflation_mom/100.0)) OVER (ORDER BY month)) AS price_index
	FROM cpi_ukraine
	WHERE month >= '2018.12.01'
)
;
CREATE VIEW macro_monthly AS 
(
SELECT 	kr_month 
		,inflation_mom
		,USD_rate_avg
		,avg_month_rate_value 
		,rate_primary 
		,rate_secondary 
		,vol_total
		,vol_primary
		,vol_secondary
		,ROUND((vol_primary   * (SELECT MAX(price_index) FROM CPI_monthly)/ price_index)::numeric, 0) AS real_vol_primary
		,ROUND((vol_secondary * (SELECT MAX(price_index) FROM CPI_monthly)/ price_index)::numeric, 0) AS real_vol_secondary
		,ROUND((vol_total     * (SELECT MAX(price_index) FROM CPI_monthly)/ price_index)::numeric, 0) AS real_vol_total
		,ROUND((vol_total/USD_rate_avg)::numeric,2) as vol_total_USD
		,(USD_rate_avg / NULLIF(LAG(USD_rate_avg, 1) OVER (ORDER BY kr_month), 0) - 1) * 100 AS usd_mom_pct
FROM Key_monthly
LEFT JOIN mortgage_new on mortgage_new.month = kr_month
LEFT JOIN FX_monthly on fx_month = kr_month
LEFT JOIN CPI_monthly on cpi_month = kr_month
)
;
WITH CTE_1 AS (
    SELECT *
          ,ROUND((real_vol_total / NULLIF(LAG(real_vol_total, 12) OVER (ORDER BY kr_month), 0) - 1) * 100, 1) AS real_vol_yoy_pct
          ,rate_primary   - LAG(rate_primary, 12)   OVER (ORDER BY kr_month) AS rate_primary_yoy_pp
          ,rate_secondary - LAG(rate_secondary, 12) OVER (ORDER BY kr_month) AS rate_secondary_yoy_pp
    FROM macro_monthly
),
CTE_2 AS (
    SELECT *
          ,real_vol_yoy_pct                                       AS vol_lead0
          ,LEAD(real_vol_yoy_pct, 1) OVER (ORDER BY kr_month)     AS vol_lead1
          ,LEAD(real_vol_yoy_pct, 2) OVER (ORDER BY kr_month)     AS vol_lead2
          ,LEAD(real_vol_yoy_pct, 3) OVER (ORDER BY kr_month)     AS vol_lead3
          ,LEAD(real_vol_yoy_pct, 4) OVER (ORDER BY kr_month)     AS vol_lead4
          ,LEAD(real_vol_yoy_pct, 5) OVER (ORDER BY kr_month)     AS vol_lead5
          ,LEAD(real_vol_yoy_pct, 6) OVER (ORDER BY kr_month)     AS vol_lead6
          ,CASE WHEN kr_month < '2022-03-01' THEN '1_before_2022'
                ELSE '2_after_2022' END                           AS period
    FROM CTE_1
)
SELECT period
      ,ROUND(CORR(rate_primary_yoy_pp, vol_lead0)::numeric, 3) AS corr_lag0
      ,ROUND(CORR(rate_primary_yoy_pp, vol_lead1)::numeric, 3) AS corr_lag1
      ,ROUND(CORR(rate_primary_yoy_pp, vol_lead2)::numeric, 3) AS corr_lag2
      ,ROUND(CORR(rate_primary_yoy_pp, vol_lead3)::numeric, 3) AS corr_lag3
      ,ROUND(CORR(rate_primary_yoy_pp, vol_lead4)::numeric, 3) AS corr_lag4
      ,ROUND(CORR(rate_primary_yoy_pp, vol_lead5)::numeric, 3) AS corr_lag5
      ,ROUND(CORR(rate_primary_yoy_pp, vol_lead6)::numeric, 3) AS corr_lag6
      ,COUNT(*) FILTER (WHERE rate_primary_yoy_pp IS NOT NULL
                          AND vol_lead0 IS NOT NULL)           AS n_lag0
      ,COUNT(*) FILTER (WHERE rate_primary_yoy_pp IS NOT NULL
                          AND vol_lead6 IS NOT NULL)           AS n_lag6
FROM CTE_2
GROUP BY period
ORDER BY period;
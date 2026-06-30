-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-final_category_bucket
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-final_category_bucket
-- fetched_at: 2026-06-30 05:05:16
--
truncate table analytics_team.final_category_bucket;

insert into analytics_team.final_category_bucket 

WITH cte_order_summary AS (
SELECT client_id as user_id,
        COUNT(DISTINCT TO_CHAR(good_till_days_date, 'mm-yyyy')) AS ordering_months,
        MIN(DATE(good_till_days_date)) first_order_date,
        CASE WHEN first_order_date <  CURRENT_DATE - 90 THEN 1 -- EBU
             WHEN first_order_date >= CURRENT_DATE - 90 THEN 0 -- NBU
             END AS Flag_EBU_NBU,
        NULLIF((CURRENT_DATE - MIN(DATE(good_till_days_date))) / 30, 0) AS months_between,
        COUNT(DISTINCT exch_order_no) AS lifetime_orders
        FROM EQ_SUMMARY.ORDER_SUMMARY WHERE STATUS = 'Traded' AND TRADED_QTY >= 1 
        GROUP BY 1 ), 
cte_user_brokerage AS (
SELECT user_id,SUM(brokerage) AS brokerage 
FROM analytics_team.user_wise_brokerage_daily 
GROUP BY 1
),

cte_user_aum AS (
SELECT client_id::varchar user_id, SUM(qty * cost_price) AS aum 
FROM eq_oms.rms_client_security_limit
GROUP BY 1
),

cte_ut AS (
select ultra_traders as id 
from analytics_team.ultra_traders
),

final_cat as (
SELECT 
    o.*, 
    b.brokerage, 
    aum.aum, 
    CASE WHEN Flag_EBU_NBU = 0 THEN 2  ELSE 0  END AS is_nbu,
    case WHEN ut.id is not null then 2 else 0 end as is_ultratrader,
    CASE 
        WHEN (Flag_EBU_NBU = 0 AND o.lifetime_orders >= 100) THEN 6
        WHEN (Flag_EBU_NBU = 0 AND o.lifetime_orders >= 50) THEN 5
        WHEN (Flag_EBU_NBU = 0 AND o.lifetime_orders >= 10) THEN 4 
        WHEN (Flag_EBU_NBU = 0 AND o.lifetime_orders >= 5) THEN 3
        WHEN (Flag_EBU_NBU = 1 AND o.lifetime_orders >= 500) THEN 4
        WHEN (Flag_EBU_NBU = 1 AND o.lifetime_orders >= 200) THEN 3
        WHEN (Flag_EBU_NBU = 1 AND o.lifetime_orders >= 50) THEN 2 
        WHEN (Flag_EBU_NBU = 1 AND o.lifetime_orders >= 10) THEN 1 
        ELSE 0 
    END AS lifetime_orders_score,     
    CASE 
        WHEN o.months_between > 0 AND b.brokerage / o.months_between >= 2000 THEN 4
        WHEN o.months_between > 0 AND b.brokerage / o.months_between >= 1000 THEN 3 
        WHEN o.months_between > 0 AND b.brokerage / o.months_between >= 250 THEN 2 
        ELSE 1 
    END AS monthly_brokerage_score,
    CASE 
        WHEN (Flag_EBU_NBU = 0 AND aum.aum >= 150000) THEN 6
        WHEN (Flag_EBU_NBU = 0 AND aum.aum >= 100000) THEN 5
        WHEN (Flag_EBU_NBU = 0 AND aum.aum >=  50000) THEN 4
        WHEN (Flag_EBU_NBU = 0 AND aum.aum >=  20000) THEN 3 
        WHEN (Flag_EBU_NBU = 0 AND aum.aum >=   5000) THEN 2 
        WHEN (Flag_EBU_NBU = 1 AND aum.aum >=  500000) THEN 5
        WHEN (Flag_EBU_NBU = 1 AND aum.aum >=  200000) THEN 4
        WHEN (Flag_EBU_NBU = 1 AND aum.aum >=  100000) THEN 3
        WHEN (Flag_EBU_NBU = 1 AND aum.aum >=   20000) THEN 2 
        WHEN (Flag_EBU_NBU = 1 AND aum.aum >=    5000) THEN 1 
        ELSE 0 
    END AS aum_score,
    CASE 
        WHEN o.ordering_months >= 10 THEN 4
        WHEN o.ordering_months >= 5 THEN 3
        WHEN o.ordering_months >= 2 THEN 2 
        ELSE 1 
    END AS transacting_months_score,
    CASE 
        WHEN o.months_between > 0 AND (o.ordering_months*100)/o.months_between >= 60 THEN 4
        WHEN o.months_between > 0 AND (o.ordering_months*100)/o.months_between >= 40 THEN 3
        WHEN o.months_between > 0 AND (o.ordering_months*100)/o.months_between >= 20 THEN 2 
        ELSE 1 
    END AS percent_transc_months_score,
    CASE 
        WHEN o.months_between > 0 AND o.lifetime_orders / o.ordering_months >= 50 THEN 4
        WHEN o.months_between > 0 AND o.lifetime_orders / o.ordering_months >= 20 THEN 3
        WHEN o.months_between > 0 AND o.lifetime_orders / o.ordering_months >= 10 THEN 2 
        ELSE 1 
    END AS average_order_per_month,
    lifetime_orders_score +is_ultratrader+monthly_brokerage_score + aum_score + transacting_months_score + percent_transc_months_score + average_order_per_month AS score,
    CASE 
        when   AUM >= 2500000 THEN 'A'
        WHEN score >= 19      THEN 'A'
        when   AUM >= 1500000 THEN 'B'
        WHEN score >= 14      THEN 'B'
        WHEN score >= 8       THEN 'C' 
        ELSE 'D' 
    END AS bucket
FROM cte_order_summary o
LEFT JOIN cte_user_brokerage b ON b.user_id = o.user_id
LEFT JOIN cte_ut ut ON b.user_id = ut.id
LEFT JOIN cte_user_aum aum ON aum.user_id = o.user_id
)

select user_id,bucket from final_cat;

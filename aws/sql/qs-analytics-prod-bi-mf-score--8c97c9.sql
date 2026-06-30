-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mf_score
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mf_score
-- fetched_at: 2026-06-30 04:17:54
--
drop table mf_score;
create table mf_score as 
select a.*,b.mf_aum,
CASE          WHEN mf_aum >= 1000000 then 4
              WHEN mf_aum >=  500000 then 3
              WHEN mf_aum >=  950000 then 2
              WHEN mf_aum >=  500    then 1 else 0 END AS mf_aum_s,
        CASE WHEN mf_amount/txns  >= 5000 then 4
              WHEN mf_amount/txns >= 2000 then 3
              WHEN mf_amount/txns >= 500 then 2
              WHEN mf_amount/txns >= 100 then 1 else 0 END AS amt_per_txn,
        CASE WHEN mf_amount/months_between  >= 30000 THEN 4
              WHEN mf_amount/months_between >= 15000 THEN 3
              WHEN mf_amount/months_between >= 2500 THEN 2 
              WHEN mf_amount/months_between >= 500 THEN 1  else 0 END AS mf_amount_s,
        CASE WHEN mf_3m_amount >= 30000 THEN 4
              WHEN mf_3m_amount >= 15000 THEN 3
              WHEN mf_3m_amount >= 2500 THEN 2 
              WHEN mf_3m_amount >= 500 THEN 1  else 0 END AS mf_3m_amount_s,
        mf_aum_s+amt_per_txn+mf_amount_s+mf_3m_amount_s as score,
        CASE  WHEN mf_aum >= 1500000 then 'AA'
              WHEN mf_aum >= 1000000 then 'AA'
              WHEN Score >= 10 THEN 'A'
              WHEN Score >= 7 THEN 'B'
              WHEN Score >= 2 THEN 'C' 
              WHEN Score >= 1 THEN 'D' else 'E' END AS bucket
from
(select  pm_user_id, count(distinct pm_transaction_id) as txns,
        min(date(transaction_date)) mf_txn_date_min,
        MONTHS_BETWEEN(Current_date, mf_txn_date_min)+1 AS months_between,
        sum(case when transaction_date >= current_date - 180 then amount else null end) mf_3m_amount,
        sum(amount) mf_amount
from    mf_transaction.mf_transaction 
where   pm_transaction_status in ('SUCCESS') and pm_transaction_type in ('PURCHASE') and pm_payment_status in ('PAYMENTDONE') group by 1) a 
left join 
(select cast(user_id as varchar) as user_id, sum(total_allocated_units*nav) as mf_aum
from (select isin,user_id,total_allocated_units,total_invested_amount from mf_portfolio.portfolio_schemeview where total_allocated_units > 0 ) a
left join (select isin, nav from mf_portfolio.portfolio_latest_nav_info) b on a.isin = b.isin
group by 1 ) b on a.pm_user_id = b.user_id ;

------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

drop table eq_score ;
create table eq_score as 
WITH cte_order_summary AS (SELECT client_id,
        COUNT(DISTINCT TO_CHAR(good_till_days_date, 'mm-yyyy')) AS ordering_months,
        MIN(DATE(good_till_days_date)) first_order_date,
        CASE WHEN first_order_date <  CURRENT_DATE - 90 THEN 1 -- EBU
             WHEN first_order_date >= CURRENT_DATE - 90 THEN 0 -- NBU
             END AS Flag_EBU_NBU,
        NULLIF((CURRENT_DATE - MIN(DATE(good_till_days_date))) / 30, 0) AS months_between,
        COUNT(DISTINCT exch_order_no) AS lifetime_orders
        FROM EQ_SUMMARY.ORDER_SUMMARY WHERE STATUS = 'Traded' AND TRADED_QTY >= 1 
        GROUP BY 1 ), 
cte_user_brokerage AS (SELECT user_id,SUM(brokerage) AS brokerage FROM analytics_team.user_wise_brokerage_daily GROUP BY 1),
cte_user_aum AS (SELECT client_id::varchar user_id, SUM(qty * cost_price) AS aum FROM eq_oms.rms_client_security_limit GROUP BY 1),
cte_ut AS (select ultra_traders id from analytics_team.ultra_traders)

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
        WHEN score >= 8      THEN 'C' 
        ELSE 'D' 
    END AS bucket
FROM cte_order_summary o
LEFT JOIN cte_user_brokerage b ON b.user_id = o.client_id
LEFT JOIN cte_ut ut ON b.user_id = ut.id
LEFT JOIN cte_user_aum aum ON aum.user_id = o.client_id;
------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

drop table final_category_buckets_mf_eq;
create table final_category_buckets_mf_eq
as 
select 
a.user_id, 
case 
when eq_bucket = 'A' or mf_bucket = 'AA' then 'A'
when eq_bucket = 'B' or mf_bucket = 'A' then 'B'
when eq_bucket = 'C' or mf_bucket = 'B' then 'C' else 'D' end as bucket
from 
(select pm_user_id:: Varchar user_id from mf_score_demo
union all
select client_id:: Varchar as user_id from eq_score_demo) a 
left join (select pm_user_id::varchar user_id, bucket as mf_bucket from mf_score_demo) mf on mf.user_id = a.user_id
left join (select client_id::varchar user_id, bucket as eq_bucket from eq_score_demo) eq on eq.user_id = a.user_id;

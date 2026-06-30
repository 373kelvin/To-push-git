-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-NBU_data_A-B-C-D_buckets_basis
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-NBU_data_A-B-C-D_buckets_basis
-- fetched_at: 2026-06-30 04:43:41
--
truncate analytics_team.final_category_bucket_NBU;

WITH FirstOrderDateCTE AS (
   SELECT   cast(client_id AS varchar) AS client_id
          , min(date(good_till_days_date)) AS FirstorderDate
   FROM     eq_summary.order_summary
   WHERE    status                     = 'Traded'
   AND      traded_qty                >   0
   AND      exch_order_no             !=  0
-- AND      cast(client_id AS varchar) = '1431838408'
   GROUP BY 1
   HAVING   FirstorderDate >= DATE(to_char(Current_date - interval '3' month,'yyyy-mm-01'))
),
OrderSummaryCTE AS (
   SELECT   cast(client_id as varchar) as client_id
          , exch_order_no
          , segment
          , product
          , palced_by
          , remarks
          , txn_type
          , traded_qty
          , avg_traded_price
          , date(good_till_days_date) AS good_till_days_date
   FROM     eq_summary.order_summary
   WHERE    status                        = 'Traded'
   AND      date(good_till_days_date)    >= DATE(to_char(Current_date - interval '3' month,'yyyy-mm-01'))
   AND      traded_qty                   >   0
   AND      exch_order_no                !=  0
-- AND      cast(client_id AS varchar)    = '1431838408'
),
BrokerageCTE AS (
   SELECT exchange_order_no
        , brokerage
   FROM   ( SELECT   exchange_order_no
                   , sum(BROKERAGE) AS brokerage
            FROM     dbo.vw_cls_trade
            WHERE    date(order_time) >= DATE(to_char(Current_date - interval '3' month,'yyyy-mm-01'))
            GROUP BY 1                                          )
            UNION ALL
          ( SELECT   exchange_order_no
                   , sum(BROKERAGE) AS brokerage
            FROM     dbo.vw_cls_trade_fno
            WHERE    date(order_time) >= DATE(to_char(Current_date - interval '3' month,'yyyy-mm-01'))
            GROUP BY 1                                          )
),
AumCTE AS (
SELECT  user_id
      , SUM(aum_eq) AS aum_eq
      , SUM(aum_mf) AS aum_mf
FROM    (
    SELECT   cast(client_id as varchar) AS user_id
           , SUM(qty * cost_price)      AS aum_eq
           , 0                          AS aum_mf
    FROM     eq_oms.rms_client_security_limit 
    GROUP BY user_id
    
    UNION ALL
    
    SELECT   cast(user_id as varchar)         AS user_id
           , 0                                AS aum_eq
           , SUM(total_allocated_units * nav) AS aum_mf
    FROM    ( SELECT  isin 
                    , user_id
                    , total_allocated_units
                    , total_invested_amount 
              FROM    mf_portfolio.portfolio_schemeview 
              WHERE   total_allocated_units > 0
             ) a LEFT JOIN 
              mf_portfolio.portfolio_latest_nav_info b ON a.isin = b.isin 
    GROUP BY user_id
        ) AS AUMBASE
GROUP BY user_id
),
Mf_BaseCTE AS (
    SELECT  pm_user_id
          , AVG(total_mf_transactions) AS avg_monthly_mf_transactions
          , AVG(total_mf_amount      ) AS avg_monthly_mf_amount
    FROM    ( SELECT   cast(pm_user_id as varchar) as pm_user_id
                     , to_char(uploaded_at,'YYYY-MM') as uploaded_at_month
                     , COUNT(DISTINCT pm_transaction_id) AS total_mf_transactions
                     , SUM(amount) AS total_mf_amount
             FROM     mf_transaction.mf_transaction
             WHERE    pm_transaction_type    = 'PURCHASE'
             AND      pm_transaction_status  = 'SUCCESS'
             AND      DATE(uploaded_at)     >=  DATE(to_char(Current_date - interval '3' month,'yyyy-mm-01'))
         --  AND      cast(pm_user_id as varchar) = '325578'
             GROUP BY 1, 2
            ) AS MF_BASE
    GROUP BY  1
),
Funds_AddedCTE AS (
    SELECT  customer_id
          , AVG(total_funds_added) AS avg_monthly_fund_added
    FROM    ( SELECT   cast(customer_id as varchar ) AS customer_id
                     , to_char(created_at,'YYYY-MM') AS created_at_month
                     , SUM(amount)                   AS total_funds_added
             FROM     eq_fms.fms_txn
             WHERE    fms_txn_type      = 'C'
             AND      payment_status    = 'S'
             AND      DATE(created_at) >=  DATE(to_char(Current_date - interval '3' month,'yyyy-mm-01'))
          -- AND      cast(customer_id as varchar) = '10765608'
             GROUP BY 1, 2
            ) AS Funds_BASE
    GROUP BY  1
)

SELECT    A.client_id
        , ISNULL(COUNT(DISTINCT B.exch_order_no ), 0) AS total_orders
        , ISNULL(COUNT(DISTINCT 
                       CASE WHEN B.segment = 'D' 
                            THEN B.exch_order_no 
                            END                 ), 0) AS total_orders_FnO
        , ISNULL(SUM(C.brokerage                ), 0) AS total_brokerage_EQ_FnO
        , ISNULL(MIN(aum_eq                     ), 0) AS aum_eq
        , ISNULL(MIN(aum_mf                     ), 0) AS aum_mf
        , ISNULL(MIN(avg_monthly_mf_transactions), 0) AS avg_monthly_mf_transactions
        , ISNULL(MIN(avg_monthly_fund_added     ), 0) AS avg_monthly_fund_added
INTO      TEMPORARY TABLE final_user_base
FROM      FirstOrderDateCTE      AS A
                                 LEFT JOIN
          OrderSummaryCTE        AS B
                                 ON A.client_id = B.client_id
                                 LEFT JOIN
          BrokerageCTE           AS C
                                 ON B.exch_order_no = C.exchange_order_no
                                 LEFT JOIN
          AumCTE                 AS E
                                 ON A.client_id = E.user_id
                                 LEFT JOIN
          Mf_BaseCTE             AS H
                                 ON A.client_id = H.pm_user_id
                                 LEFT JOIN
          Funds_AddedCTE         AS I
                                 ON A.client_id = I.customer_id
GROUP BY  A.client_id;

insert into analytics_team.final_category_bucket_NBU

SELECT client_id
     , total_orders
     , CASE WHEN total_orders  = 0 THEN  0
            WHEN total_orders  = 1 THEN  2
            WHEN total_orders  = 2 THEN  5
            WHEN total_orders  = 3 THEN 10
            WHEN total_orders >= 4 THEN 15
            END AS total_orders_score
            
     , total_orders_FnO
     , CASE WHEN total_orders_FnO  =  0                            THEN 0
            WHEN total_orders_FnO >=  1 AND total_orders_FnO <=  2 THEN 5
            WHEN total_orders_FnO >   2 AND total_orders_FnO <= 30 THEN 10
            WHEN total_orders_FnO >  30                            THEN 15
            END AS total_orders_FnO_score
            
     , total_brokerage_EQ_FnO
     , CASE WHEN total_brokerage_EQ_FnO >=   0 AND total_brokerage_EQ_FnO <=  50 THEN 0
            WHEN total_brokerage_EQ_FnO >   50 AND total_brokerage_EQ_FnO <= 100 THEN 2
            WHEN total_brokerage_EQ_FnO >  100 AND total_brokerage_EQ_FnO <= 150 THEN 5
            WHEN total_brokerage_EQ_FnO >  150 AND total_brokerage_EQ_FnO <= 250 THEN 10
            WHEN total_brokerage_EQ_FnO >  250                                   THEN 15
            END AS total_brokerage_EQ_FnO_score
            
     , aum_eq
     , CASE WHEN aum_eq >=     0 AND aum_eq <=  1000 THEN  0
            WHEN aum_eq >   1000 AND aum_eq <= 10000 THEN  2
            WHEN aum_eq >  10000 AND aum_eq <= 15000 THEN  5
            WHEN aum_eq >  15000 AND aum_eq <= 20000 THEN 10
            WHEN aum_eq >  20000                     THEN 15
            END AS aum_eq_score

     , aum_mf
     , CASE WHEN aum_mf >=     0 AND aum_mf <=  1000 THEN  0
            WHEN aum_mf >   1000 AND aum_mf <=  5000 THEN  2
            WHEN aum_mf >   5000 AND aum_mf <= 10000 THEN  5
            WHEN aum_mf >  10000 AND aum_mf <= 50000 THEN 10
            WHEN aum_mf >  50000                     THEN 15
            END AS aum_mf_score
            
     , avg_monthly_mf_transactions
     , CASE WHEN avg_monthly_mf_transactions  =  0                                      THEN  0
            WHEN avg_monthly_mf_transactions >=  1 AND avg_monthly_mf_transactions <  5 THEN  5
            WHEN avg_monthly_mf_transactions >=  5 AND avg_monthly_mf_transactions < 10 THEN 10
            WHEN avg_monthly_mf_transactions >= 10                                      THEN 15
            END AS avg_monthly_mf_transactions_score
            
     , avg_monthly_fund_added
     , CASE WHEN avg_monthly_fund_added >=     0 AND avg_monthly_fund_added <= 10000 THEN  0
            WHEN avg_monthly_fund_added >  10000 AND avg_monthly_fund_added <= 25000 THEN  2
            WHEN avg_monthly_fund_added >  25000 AND avg_monthly_fund_added <= 30000 THEN  5
            WHEN avg_monthly_fund_added >  30000 AND avg_monthly_fund_added <= 50000 THEN 10
            WHEN avg_monthly_fund_added >  50000                                     THEN 15
            END AS avg_monthly_fund_added_score

     , total_orders_score +
       total_orders_FnO_score +
       total_brokerage_EQ_FnO_score +
       aum_eq_score +
       aum_mf_score +
       avg_monthly_mf_transactions_score +
       avg_monthly_fund_added_score       AS total_score

     , CASE WHEN total_score >=  0 AND total_score < 10 THEN 'D'
            WHEN total_score >= 10 AND total_score < 16 THEN 'C'
            WHEN total_score >= 16 AND total_score < 31 THEN 'B'
            WHEN total_score >= 31                      THEN 'A'
            END AS bucket

FROM   final_user_base;

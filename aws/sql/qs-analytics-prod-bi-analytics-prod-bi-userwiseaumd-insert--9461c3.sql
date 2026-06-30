-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics-prod-bi-userWiseAumD-insert
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics-prod-bi-userWiseAumD-insert
-- fetched_at: 2026-06-30 04:55:12
--
insert into analytics_team.user_wise_aum_daily 
SELECT  user_id,
        current_date::date created_at
      , SUM(aum_eq) AS aum_eq
      , SUM(aum_mf) AS aum_mf
FROM    (
    SELECT   cast(client_id as bigint) AS user_id
           , SUM(qty * cost_price)      AS aum_eq
           , 0                          AS aum_mf
    FROM     eq_oms.rms_client_security_limit 
    GROUP BY user_id
    having aum_eq >= 1
    UNION ALL
    
    SELECT   cast(user_id as bigint)         AS user_id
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
    having aum_mf >= 1
        ) AS AUMBASE
GROUP BY user_id

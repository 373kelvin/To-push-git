-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-analytics-prod-bi-ipo_mandate
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-analytics-prod-bi-ipo_mandate
-- fetched_at: 2026-06-30 04:52:26
--
truncate table  analytics_team.ipo_mandate;
INSERT INTO analytics_team.ipo_mandate
SELECT 
    user_id,
    enc_first_name,
    IPO_NAME,
    CASE 
        WHEN application_status IN ('PAYMENT_SUCCESS', 'PAYMENT_FAILED') THEN 1
        ELSE 0
    END AS mandate_approved
FROM (
    SELECT   
        a.customer_id::varchar AS user_id,
        a.ipo_id,
        b.bidding_start_date AS open_date, 
        b.bidding_end_date AS closed_date,
        b.name AS IPO_NAME,
        a.application_status,
        CURRENT_DATE AS updated_at,
        c.enc_first_name
    FROM ipo_data.ipo_application AS a
    LEFT JOIN ipo_data.ipo_master AS b  
        ON a.symbol = b.symbol
    LEFT JOIN mf_kyc.kyc_user_details as c on a.customer_id = c.user_id
    WHERE a.application_status IN (
          'PAYMENT_FAILED', 
          'PAYMENT_SUCCESS', 
          'SUBMITTED', 
          'VERIFIED'
      )
) AS subquery;

-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mf_sip_bifurcation_monthly
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mf_sip_bifurcation_monthly
-- fetched_at: 2026-06-30 04:18:33
--
-- 2-MONTH INCREMENTAL refresh for analytics_gold.mf_sip_bifurcation_monthly (transactional DELETE + INSERT).
-- Only the current + previous month are deleted & rebuilt each run; older months are preserved.
-- active_sips uses the full SIP history; dates_cte is limited to the last 2 months so the
-- active_sips cross join stays cheap, and the flow joins (b/c/d) are LEFT-joined to those 2 months.
BEGIN;

DELETE FROM analytics_gold.mf_sip_bifurcation_monthly
WHERE dates >= date_trunc('month', add_months(getdate(), -1))::date;
INSERT INTO analytics_gold.mf_sip_bifurcation_monthly

SELECT
    TO_DATE(TO_CHAR(a.months,'YYYY-MM') || '-01','YYYY-MM-DD') AS month,
    a.sip_frequency,
    a.payment_sip_type,
    SUM(COALESCE(d.new_sips,0)) AS new_sips,
    MAX(COALESCE(a.active_sips,0)) AS active_sips,
    SUM(COALESCE(b.sip_transactions,0)) AS sip_transactions,
    SUM(COALESCE(c.total_deleted_sips,0)) AS total_deleted_sips,
    SUM(COALESCE(c."3cf_deleted_sips",0)) AS "3cf_deleted_sips",
    SUM(COALESCE(c.voluntary_deleted_sips,0)) AS voluntary_deleted_sips,
    GETDATE() + INTERVAL '5 hours 30 minutes' AS updated_at

FROM (

    WITH dates_cte AS (
        SELECT dateadd(month, -n, date_trunc('month', getdate())) AS months
        FROM (
            SELECT row_number() OVER () - 1 AS n
            FROM mf_transaction.mf_user_sip
            LIMIT 2
        ) x
    ),

    sips AS (
        SELECT
            a.id AS sip_id,
            a.sip_frequency,
            a.payment_sip_type,
            a.sip_registered_date,
            COALESCE(b.sip_deleted_date, '2099-12-31'::date) AS sip_deleted_date
        FROM (
            SELECT DISTINCT
                id,
                sip_registered_date::date AS sip_registered_date,
                COALESCE(special_type, sip_frequency) AS sip_frequency,
                payment_sip_type
            FROM mf_transaction.mf_user_sip
            WHERE status = 'ACTIVE'
        ) a
        LEFT JOIN (
            SELECT
                internal_ref_num,
                DATE(created_date) AS sip_deleted_date
            FROM mf_transaction.deleted_user_sip
        ) b
            ON a.id = b.internal_ref_num
    )

    SELECT
        d.months,
        s.sip_frequency,
        s.payment_sip_type,
        COUNT(DISTINCT s.sip_id) AS active_sips
    FROM dates_cte d
    INNER JOIN sips s
        ON d.months >= DATE_TRUNC('month', s.sip_registered_date)
       AND d.months <= DATE_TRUNC('month', s.sip_deleted_date)
    GROUP BY 1,2,3

) a

LEFT JOIN (

    SELECT
        TO_DATE(TO_CHAR(transaction_date,'YYYY-MM') || '-01','YYYY-MM-DD') AS months,
        COALESCE(special_type, a.sip_frequency) AS sip_frequency,
        payment_sip_type,
        COUNT(DISTINCT pm_transaction_id) AS sip_transactions
    FROM mf_transaction.mf_transaction a
    LEFT JOIN mf_transaction.mf_user_sip b
        ON b.id = a.mf_sip_entity
    WHERE pm_transaction_status = 'SUCCESS'
      AND pm_payment_status = 'PAYMENTDONE'
    GROUP BY 1,2,3

) b
    ON a.months = b.months
   AND a.sip_frequency = b.sip_frequency
   AND a.payment_sip_type = b.payment_sip_type

LEFT JOIN (

    SELECT
        TO_DATE(TO_CHAR(created_date,'YYYY-MM') || '-01','YYYY-MM-DD') AS months,
        COALESCE(special_type, sip_frequency) AS sip_frequency,
        payment_sip_type,
        COUNT(DISTINCT internal_ref_num) AS total_deleted_sips,
        COUNT(DISTINCT CASE
            WHEN cxl_reason IN (
                'Due to 3 Consecutive SIP failures',
                'Due to 3 Consecutive failures'
            )
            THEN internal_ref_num
        END) AS "3cf_deleted_sips",
        COUNT(DISTINCT CASE
            WHEN cxl_reason NOT IN (
                'Due to 3 Consecutive SIP failures',
                'Due to 3 Consecutive failures'
            )
            THEN internal_ref_num
        END) AS voluntary_deleted_sips
    FROM mf_transaction.deleted_user_sip a
    LEFT JOIN mf_transaction.mf_user_sip b
        ON a.internal_ref_num = b.id
    GROUP BY 1,2,3

) c
    ON a.months = c.months
   AND a.sip_frequency = c.sip_frequency
   AND a.payment_sip_type = c.payment_sip_type

LEFT JOIN (

    SELECT
        TO_DATE(TO_CHAR(sip_registered_date,'YYYY-MM') || '-01','YYYY-MM-DD') AS months,
        COALESCE(special_type, sip_frequency) AS sip_frequency,
        payment_sip_type,
        COUNT(DISTINCT id) AS new_sips
    FROM mf_transaction.mf_user_sip
    WHERE status IN ('ACTIVE','DELETED')
    GROUP BY 1,2,3

) d
    ON a.months = d.months
   AND a.sip_frequency = d.sip_frequency
   AND a.payment_sip_type = d.payment_sip_type

GROUP BY
    1,2,3

ORDER BY
    1,
    CASE
        WHEN a.sip_frequency = 'DAILY' THEN 1
        WHEN a.sip_frequency = 'WEEKLY' THEN 2
        WHEN a.sip_frequency = 'MONTHLY' THEN 3
        ELSE 4
    END;

COMMIT;

SELECT
    COUNT(*) AS rows_loaded,
    MAX(updated_at) AS updated_at
FROM analytics_gold.mf_sip_bifurcation_monthly;

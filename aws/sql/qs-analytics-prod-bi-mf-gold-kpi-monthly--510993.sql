-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mf_gold_kpi_monthly
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mf_gold_kpi_monthly
-- fetched_at: 2026-06-30 04:16:11
--
BEGIN;

DELETE FROM analytics_gold.mf_gold_kpi_monthly
WHERE date >= DATE_TRUNC('month', DATEADD(month, -1, GETDATE()));

INSERT INTO analytics_gold.mf_gold_kpi_monthly

WITH base_txn AS (
    SELECT
        t.mf_sip_entity,
        t.pm_transaction_id,
        t.transaction_date,
        DATE_TRUNC(
            'month',
            CONVERT_TIMEZONE('Asia/Kolkata', t.transaction_date)::DATE
        )::DATE AS txn_month,
        t.pm_investment_type,
        t.pm_transaction_type,
        t.pm_payment_status,
        t.sip_frequency,
        t.bse_sip_date,
        t.amount,
        u.user_id,
        u.special_type
    FROM mf_transaction.mf_transaction t
    LEFT JOIN mf_transaction.mf_user_sip u
        ON t.mf_sip_entity = u.id
    WHERE t.pm_payment_status = 'PAYMENTDONE'
      AND t.pm_transaction_status IN ('SUCCESS', 'UPLOADED')
),

sip_base AS (
    SELECT *
    FROM base_txn
    WHERE pm_investment_type = 'SIP'
      AND bse_sip_date IS NULL
),

lumpsum_agg AS (
    SELECT
        DATE_TRUNC(
            'month',
            CONVERT_TIMEZONE('Asia/Kolkata', transaction_date)::DATE
        )::DATE AS txn_month,
        COUNT(DISTINCT pm_transaction_id) AS lumpsum_txns,
        COUNT(DISTINCT pm_user_id) AS lumpsum_users
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_type = 'PURCHASE'
      AND pm_payment_status = 'PAYMENTDONE'
      AND pm_investment_type = 'LUMPSUM'
      AND pm_transaction_status IN ('SUCCESS', 'UPLOADED')
    GROUP BY 1
),

all_users AS (
    SELECT txn_month, user_id
    FROM sip_base

    UNION

    SELECT
        DATE_TRUNC(
            'month',
            CONVERT_TIMEZONE('Asia/Kolkata', transaction_date)::DATE
        )::DATE AS txn_month,
        pm_user_id
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_type = 'PURCHASE'
      AND pm_payment_status = 'PAYMENTDONE'
      AND pm_investment_type = 'LUMPSUM'
      AND pm_transaction_status IN ('SUCCESS', 'UPLOADED')
),

all_users_agg AS (
    SELECT
        txn_month,
        COUNT(DISTINCT user_id) AS total_users
    FROM all_users
    GROUP BY 1
),

sip_txn_summary AS (
    SELECT
        mf_sip_entity,
        MIN(CONVERT_TIMEZONE('Asia/Kolkata', transaction_date)::DATE) AS first_txn_date,
        MAX(CONVERT_TIMEZONE('Asia/Kolkata', transaction_date)::DATE) AS last_txn_date
    FROM mf_transaction.mf_transaction
    WHERE pm_transaction_type = 'PURCHASE'
      AND pm_payment_status = 'PAYMENTDONE'
      AND pm_transaction_status IN ('SUCCESS', 'UPLOADED')
      AND pm_investment_type = 'SIP'
    GROUP BY 1
),

sip_cancel_dedup AS (
    SELECT
        a.id AS sip_id,
        DATE_TRUNC(
            'month',
            CONVERT_TIMEZONE('Asia/Kolkata', MIN(c.created_date))::DATE
        )::DATE AS cancel_month
    FROM mf_transaction.mf_user_sip a
    JOIN mf_transaction.deleted_user_sip c
        ON a.id = c.internal_ref_num
    WHERE a.status = 'DELETED'
    GROUP BY 1
),

sip_cancel_classified AS (
    SELECT
        d.cancel_month,
        d.sip_id,
        a.user_id,
        CASE
            WHEN s.first_txn_date IS NULL THEN 'M0'
            WHEN TO_CHAR(s.first_txn_date, 'YYYY-MM')
               = TO_CHAR(s.last_txn_date, 'YYYY-MM')
            THEN 'M0'
            ELSE 'M1_PLUS'
        END AS bucket
    FROM sip_cancel_dedup d
    LEFT JOIN mf_transaction.mf_user_sip a
        ON d.sip_id = a.id
    LEFT JOIN sip_txn_summary s
        ON d.sip_id = s.mf_sip_entity
),

sip_cancel AS (
    SELECT
        cancel_month,
        COUNT(DISTINCT sip_id) AS total_cancelled,
        COUNT(DISTINCT CASE WHEN bucket = 'M0' THEN sip_id END) AS cancelled_m0,
        COUNT(DISTINCT CASE WHEN bucket = 'M1_PLUS' THEN sip_id END) AS cancelled_m1_plus,
        COUNT(DISTINCT user_id) AS cancelled_users
    FROM sip_cancel_classified
    GROUP BY 1
)

SELECT
    sb.txn_month AS date,

    COUNT(DISTINCT sb.pm_transaction_id) + COALESCE(MAX(l.lumpsum_txns), 0)
        AS mf_total_registrations_lumpsum_orders,

    COUNT(DISTINCT sb.mf_sip_entity)
        AS mf_total_sip_registrations,

    COUNT(DISTINCT CASE
        WHEN sb.sip_frequency = 'DAILY'
        THEN sb.mf_sip_entity
    END) AS mf_daily_sip_registrations,

    COUNT(DISTINCT CASE
        WHEN sb.sip_frequency = 'MONTHLY'
         AND (sb.special_type IS NULL OR sb.special_type <> 'WEEKLY')
        THEN sb.mf_sip_entity
    END) AS mf_monthly_sip_registrations,

    COUNT(DISTINCT CASE
        WHEN sb.special_type = 'WEEKLY'
        THEN sb.mf_sip_entity
    END) AS mf_weekly_sip_registrations,

    COALESCE(MAX(sc.total_cancelled), 0)
        AS mf_total_sip_registrations_cancelled,

    COALESCE(MAX(sc.cancelled_m0), 0)
        AS mf_sip_registrations_cancelled_m0,

    COALESCE(MAX(sc.cancelled_m1_plus), 0)
        AS mf_sip_registrations_cancelled_m1_plus,

    COALESCE(MAX(sc.cancelled_users), 0)
        AS mf_total_sip_cancelled_users,

    COUNT(DISTINCT sb.mf_sip_entity)
        - COALESCE(MAX(sc.total_cancelled), 0)
        AS mf_net_sip_registrations,

    COALESCE(MAX(l.lumpsum_txns), 0)
        AS mf_total_lumpsum_orders,

    COALESCE(MAX(l.lumpsum_users), 0)
        AS mf_lumpsum_users,

    COALESCE(MAX(u.total_users), 0)
        AS mf_total_registration_users,

    COUNT(DISTINCT sb.user_id)
        AS mf_total_sip_registration_users,

    COUNT(DISTINCT CASE
        WHEN sb.sip_frequency = 'DAILY'
        THEN sb.user_id
    END) AS mf_daily_sip_registration_users,

    COUNT(DISTINCT CASE
        WHEN sb.sip_frequency = 'MONTHLY'
         AND (sb.special_type IS NULL OR sb.special_type <> 'WEEKLY')
        THEN sb.user_id
    END) AS mf_monthly_sip_registration_users,

    COUNT(DISTINCT CASE
        WHEN sb.special_type = 'WEEKLY'
        THEN sb.user_id
    END) AS mf_weekly_sip_registration_users,

    AVG(sb.amount)
        AS mf_avg_sip_registration_amount,

    AVG(CASE
        WHEN sb.sip_frequency = 'DAILY'
        THEN sb.amount
    END) AS mf_avg_daily_sip_registration_amount,

    AVG(DISTINCT CASE
        WHEN sb.sip_frequency = 'MONTHLY'
         AND (sb.special_type IS NULL OR sb.special_type <> 'WEEKLY')
        THEN sb.amount
    END) AS mf_avg_monthly_sip_registration_amount,

    AVG(CASE
        WHEN sb.special_type = 'WEEKLY'
        THEN sb.amount
    END) AS mf_avg_weekly_sip_registration_amount,

    GETDATE() + INTERVAL '5 hours 30 minutes' AS updated_at

FROM sip_base sb
LEFT JOIN lumpsum_agg l
    ON sb.txn_month = l.txn_month
LEFT JOIN all_users_agg u
    ON sb.txn_month = u.txn_month
LEFT JOIN sip_cancel sc
    ON sb.txn_month = sc.cancel_month

GROUP BY
    sb.txn_month

ORDER BY 1 DESC;

COMMIT;

SELECT
    COUNT(*) AS rows_loaded,
    MAX(updated_at) AS updated_at
FROM analytics_gold.mf_gold_kpi_monthly;

-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mf_gold_user_mtu
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mf_gold_user_mtu
-- fetched_at: 2026-06-30 04:16:56
--
-- Redash 21359 | analytics_gold.mf_gold_user_mtu
-- Pattern: incremental 2-month IST rebuild → merge with history → validate → atomic swap
-- Rebuilds current month + last month; retains prod rows with date < last-month start
-- Date column: date (month bucket) | Business key: date | Freshness: max(date) >= month of T-1
-- Row variance: 90% on full merged row count | SORTKEY(date)

DROP TABLE IF EXISTS analytics_gold.mf_gold_user_mtu_tmp;

CREATE TABLE analytics_gold.mf_gold_user_mtu_tmp
DISTSTYLE AUTO
SORTKEY (date)
AS
WITH params AS (
    SELECT
        CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE AS ist_today,
        CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE - 1 AS ist_through,
        DATE_TRUNC('month', DATEADD(month, -1, CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE))::DATE AS month_from,
        DATE_TRUNC('month', CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE)::DATE AS month_through
),
txn AS (
    SELECT
        DATE_TRUNC('month', CONVERT_TIMEZONE('Asia/Kolkata', transaction_date)::DATE)::DATE AS month_date,
        transaction_date,
        pm_user_id,
        pm_transaction_type,
        pm_investment_type,
        pm_transaction_id,
        amount
    FROM mf_transaction.mf_transaction
    CROSS JOIN params p
    WHERE pm_transaction_status IN ('SUCCESS', 'UPLOADED', 'AMOUNTCREDITED')
      AND pm_transaction_id NOT LIKE 'E%'
      AND CONVERT_TIMEZONE('Asia/Kolkata', transaction_date)::DATE <= p.ist_through
      AND DATE_TRUNC('month', CONVERT_TIMEZONE('Asia/Kolkata', transaction_date)::DATE)::DATE
          BETWEEN p.month_from AND p.month_through
),
incremental_rows AS (
    SELECT
        month_date::DATE AS date,
        COUNT(DISTINCT CASE
            WHEN pm_transaction_type NOT IN ('INSTANT_REDEEM', 'NORMAL_REDEEM')
            THEN pm_user_id END) AS mf_mtu,
        COUNT(DISTINCT CASE
            WHEN pm_transaction_type = 'PURCHASE' AND pm_investment_type = 'LUMPSUM'
            THEN pm_user_id END) AS lumpsum_users,
        COUNT(DISTINCT CASE
            WHEN pm_transaction_type = 'PURCHASE' AND pm_investment_type = 'LUMPSUM'
            THEN pm_transaction_id END) AS lumpsum_txn,
        COUNT(DISTINCT CASE
            WHEN pm_transaction_type = 'PURCHASE' AND pm_investment_type = 'SIP'
            THEN pm_user_id END) AS sip_users,
        COUNT(DISTINCT CASE
            WHEN pm_transaction_type = 'PURCHASE' AND pm_investment_type = 'SIP'
            THEN pm_transaction_id END) AS sip_txn,
        COUNT(DISTINCT CASE
            WHEN pm_transaction_type IN ('INSTANT_REDEEM', 'NORMAL_REDEEM')
            THEN pm_user_id END) AS redemption_users,
        COUNT(DISTINCT CASE
            WHEN pm_transaction_type IN ('INSTANT_REDEEM', 'NORMAL_REDEEM')
            THEN pm_transaction_id END) AS redemption_txn,
        SUM(CASE
            WHEN pm_transaction_type = 'PURCHASE' AND pm_investment_type = 'LUMPSUM'
            THEN amount ELSE 0 END) AS lumpsum_amount,
        SUM(CASE
            WHEN pm_transaction_type = 'PURCHASE' AND pm_investment_type = 'SIP'
            THEN amount ELSE 0 END) AS sip_amount,
        SUM(CASE
            WHEN pm_transaction_type = 'PURCHASE'
            THEN amount ELSE 0 END) AS purchase_amount,
        SUM(CASE
            WHEN pm_transaction_type IN ('INSTANT_REDEEM', 'NORMAL_REDEEM')
            THEN amount ELSE 0 END) AS redemption_amount,
        SUM(CASE
            WHEN pm_transaction_type = 'PURCHASE' THEN amount
            WHEN pm_transaction_type IN ('INSTANT_REDEEM', 'NORMAL_REDEEM') THEN -amount
            ELSE 0 END) AS net_amount_addition,
        GETDATE() + INTERVAL '5 hours 30 minutes' AS updated_at
    FROM txn
    GROUP BY 1
)
SELECT
    h.date,
    h.mf_mtu,
    h.lumpsum_users,
    h.lumpsum_txn,
    h.sip_users,
    h.sip_txn,
    h.redemption_users,
    h.redemption_txn,
    h.lumpsum_amount,
    h.sip_amount,
    h.purchase_amount,
    h.redemption_amount,
    h.net_amount_addition,
    h.updated_at
FROM analytics_gold.mf_gold_user_mtu h
CROSS JOIN params p
WHERE h.date < p.month_from
UNION ALL
SELECT
    date,
    mf_mtu,
    lumpsum_users,
    lumpsum_txn,
    sip_users,
    sip_txn,
    redemption_users,
    redemption_txn,
    lumpsum_amount,
    sip_amount,
    purchase_amount,
    redemption_amount,
    net_amount_addition,
    updated_at
FROM incremental_rows;

DROP TABLE IF EXISTS analytics_team._swap_gate_mf_gold_user_mtu;

CREATE TABLE analytics_team._swap_gate_mf_gold_user_mtu AS
WITH
params AS (
    SELECT
        CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE - 1 AS ist_through,
        DATE_TRUNC('month', DATEADD(month, -1, CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE))::DATE AS month_from,
        DATE_TRUNC('month', CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE)::DATE AS month_through
),
prod_stats AS (
    SELECT COUNT(*)::BIGINT AS row_count, MAX(date) AS max_date
    FROM analytics_gold.mf_gold_user_mtu
),
tmp_stats AS (
    SELECT COUNT(*)::BIGINT AS row_count, MAX(date) AS max_date
    FROM analytics_gold.mf_gold_user_mtu_tmp
),
incr_stats AS (
    SELECT COUNT(*)::BIGINT AS row_count, MAX(date) AS max_date
    FROM analytics_gold.mf_gold_user_mtu_tmp t
    CROSS JOIN params p
    WHERE t.date >= p.month_from
),
prod_window AS (
    SELECT COUNT(*)::BIGINT AS row_count
    FROM analytics_gold.mf_gold_user_mtu p
    CROSS JOIN params pr
    WHERE p.date BETWEEN pr.month_from AND pr.month_through
),
dup_check AS (
    SELECT COUNT(*)::BIGINT AS dup_key_groups
    FROM (
        SELECT date, COUNT(*) AS c
        FROM analytics_gold.mf_gold_user_mtu_tmp
        GROUP BY 1
        HAVING COUNT(*) > 1
    ) d
),
null_check AS (
    SELECT COUNT(*)::BIGINT AS null_violations
    FROM analytics_gold.mf_gold_user_mtu_tmp
    WHERE date IS NULL OR updated_at IS NULL
),
sanity_check AS (
    SELECT COUNT(*)::BIGINT AS bad_mtu
    FROM analytics_gold.mf_gold_user_mtu_tmp
    WHERE mf_mtu < 0 OR purchase_amount < 0
),
current_month_check AS (
    SELECT COUNT(*)::BIGINT AS missing_current_month
    FROM (
        SELECT 1
        WHERE NOT EXISTS (
            SELECT 1
            FROM analytics_gold.mf_gold_user_mtu_tmp
            WHERE date = (SELECT month_through FROM params)
        )
    ) x
),
rules AS (
    SELECT
        pr.row_count AS prod_row_count,
        t.row_count AS tmp_row_count,
        pw.row_count AS prod_window_row_count,
        i.row_count AS incr_row_count,
        pr.max_date AS prod_max_date,
        t.max_date AS tmp_max_date,
        d.dup_key_groups,
        n.null_violations,
        s.bad_mtu,
        cm.missing_current_month,
        (t.row_count > 0) AS rule1_row_count_gt_zero,
        (t.max_date >= COALESCE(pr.max_date, DATE '1900-01-01')) AS rule2_max_date_not_regressed,
        (t.row_count >= COALESCE(pr.row_count, 0) * 0.90) AS rule3_row_variance,
        (t.max_date >= (SELECT month_through FROM params)) AS rule4_freshness,
        (d.dup_key_groups = 0) AS rule5_no_duplicates,
        (n.null_violations = 0) AS rule6_no_null_keys,
        (s.bad_mtu = 0) AS rule7_sanity,
        (i.row_count > 0) AS rule8_incr_window_gt_zero,
        (cm.missing_current_month = 0) AS rule9_current_month_present
    FROM prod_stats pr
    CROSS JOIN tmp_stats t
    CROSS JOIN incr_stats i
    CROSS JOIN prod_window pw
    CROSS JOIN dup_check d
    CROSS JOIN null_check n
    CROSS JOIN sanity_check s
    CROSS JOIN current_month_check cm
)
SELECT
    'mf_gold_user_mtu'::VARCHAR(128) AS target_table,
    GETDATE() AS validated_at,
    prod_row_count,
    tmp_row_count,
    prod_window_row_count,
    incr_row_count,
    prod_max_date,
    tmp_max_date,
    dup_key_groups,
    null_violations,
    bad_mtu,
    missing_current_month,
    rule1_row_count_gt_zero,
    rule2_max_date_not_regressed,
    rule3_row_variance,
    rule4_freshness,
    rule5_no_duplicates,
    rule6_no_null_keys,
    rule7_sanity,
    rule8_incr_window_gt_zero,
    rule9_current_month_present,
    (
        rule1_row_count_gt_zero
        AND rule2_max_date_not_regressed
        AND rule3_row_variance
        AND rule4_freshness
        AND rule5_no_duplicates
        AND rule6_no_null_keys
        AND rule7_sanity
        AND rule8_incr_window_gt_zero
        AND rule9_current_month_present
    ) AS swap_allowed,
    CASE
        WHEN (
            rule1_row_count_gt_zero
            AND rule2_max_date_not_regressed
            AND rule3_row_variance
            AND rule4_freshness
            AND rule5_no_duplicates
            AND rule6_no_null_keys
            AND rule7_sanity
            AND rule8_incr_window_gt_zero
            AND rule9_current_month_present
        ) THEN 'PASS'
        ELSE 'FAIL'
    END AS overall_status,
    TRIM(BOTH '; ' FROM
        CASE WHEN NOT rule1_row_count_gt_zero THEN 'rule1: tmp row count is zero;' ELSE '' END
        || CASE WHEN NOT rule2_max_date_not_regressed THEN 'rule2: tmp max month older than prod;' ELSE '' END
        || CASE WHEN NOT rule3_row_variance THEN 'rule3: merged row count below 90% of prod;' ELSE '' END
        || CASE WHEN NOT rule4_freshness THEN 'rule4: missing current-month bucket;' ELSE '' END
        || CASE WHEN NOT rule5_no_duplicates THEN 'rule5: duplicate month keys;' ELSE '' END
        || CASE WHEN NOT rule6_no_null_keys THEN 'rule6: null date or updated_at;' ELSE '' END
        || CASE WHEN NOT rule7_sanity THEN 'rule7: negative mtu or purchase_amount;' ELSE '' END
        || CASE WHEN NOT rule8_incr_window_gt_zero THEN 'rule8: zero rows in 2-month window;' ELSE '' END
        || CASE WHEN NOT rule9_current_month_present THEN 'rule9: missing current-month row;' ELSE '' END
    ) AS failure_reasons
FROM rules;

DROP TABLE IF EXISTS analytics_gold._swap_gate_mf_gold_user_mtu;

CALL analytics_gold.sp_etl_atomic_swap(CAST('mf_gold_user_mtu' AS VARCHAR));
ANALYZE analytics_gold.mf_gold_user_mtu;

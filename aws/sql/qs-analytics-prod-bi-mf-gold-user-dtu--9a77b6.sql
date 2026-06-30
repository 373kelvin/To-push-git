-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mf_gold_user_dtu
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mf_gold_user_dtu
-- fetched_at: 2026-06-30 04:16:50
--
-- Redash 22692 | analytics_gold.mf_gold_user_dtu
-- Pattern: incremental 7-day IST rebuild → merge with history → validate → atomic swap
-- Rebuilds IST [today-7, today-1]; retains prod rows with date < today-7
-- Date column: date | Business key: date | Freshness: max(date) >= IST today - 1
-- Row variance: 90% on full merged row count | SORTKEY(date)

DROP TABLE IF EXISTS analytics_gold.mf_gold_user_dtu_tmp;

CREATE TABLE analytics_gold.mf_gold_user_dtu_tmp
DISTSTYLE AUTO
SORTKEY (date)
AS
WITH params AS (
    SELECT
        CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE - 1 AS ist_through,
        CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE - 7 AS ist_from
),
txn AS (
    SELECT
        CONVERT_TIMEZONE('Asia/Kolkata', transaction_date)::DATE AS txn_date,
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
      AND CONVERT_TIMEZONE('Asia/Kolkata', transaction_date)::DATE BETWEEN p.ist_from AND p.ist_through
),
incremental_rows AS (
    SELECT
        txn_date::DATE AS date,
        COUNT(DISTINCT CASE
            WHEN pm_transaction_type NOT IN ('INSTANT_REDEEM', 'NORMAL_REDEEM')
            THEN pm_user_id END) AS dtu_mf,
        COUNT(DISTINCT CASE
            WHEN pm_transaction_type = 'PURCHASE' AND pm_investment_type = 'LUMPSUM'
            THEN pm_transaction_id END) AS lumpsum_txn,
        SUM(CASE
            WHEN pm_transaction_type = 'PURCHASE' AND pm_investment_type = 'LUMPSUM'
            THEN amount ELSE 0 END) AS lumpsum_amount,
        COUNT(DISTINCT CASE
            WHEN pm_transaction_type = 'PURCHASE' AND pm_investment_type = 'SIP'
            THEN pm_transaction_id END) AS sip_txn,
        SUM(CASE
            WHEN pm_transaction_type = 'PURCHASE' AND pm_investment_type = 'SIP'
            THEN amount ELSE 0 END) AS sip_amount,
        COUNT(DISTINCT CASE
            WHEN pm_transaction_type IN ('INSTANT_REDEEM', 'NORMAL_REDEEM')
            THEN pm_transaction_id END) AS redemption_txn,
        SUM(CASE
            WHEN pm_transaction_type IN ('INSTANT_REDEEM', 'NORMAL_REDEEM')
            THEN amount ELSE 0 END) AS redemption_amount,
        COUNT(DISTINCT CASE
            WHEN pm_transaction_type = 'PURCHASE'
            THEN pm_transaction_id END) AS purchase_txn,
        SUM(CASE
            WHEN pm_transaction_type = 'PURCHASE'
            THEN amount ELSE 0 END) AS purchase_amount,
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
    h.dtu_mf,
    h.lumpsum_txn,
    h.lumpsum_amount,
    h.sip_txn,
    h.sip_amount,
    h.redemption_txn,
    h.redemption_amount,
    h.purchase_txn,
    h.purchase_amount,
    h.net_amount_addition,
    h.updated_at
FROM analytics_gold.mf_gold_user_dtu h
CROSS JOIN params p
WHERE h.date < p.ist_from
UNION ALL
SELECT
    date,
    dtu_mf,
    lumpsum_txn,
    lumpsum_amount,
    sip_txn,
    sip_amount,
    redemption_txn,
    redemption_amount,
    purchase_txn,
    purchase_amount,
    net_amount_addition,
    updated_at
FROM incremental_rows;

DROP TABLE IF EXISTS analytics_team._swap_gate_mf_gold_user_dtu;

CREATE TABLE analytics_team._swap_gate_mf_gold_user_dtu AS
WITH
params AS (
    SELECT
        CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE - 1 AS ist_through,
        CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE - 7 AS ist_from
),
prod_stats AS (
    SELECT COUNT(*)::BIGINT AS row_count, MAX(date) AS max_date
    FROM analytics_gold.mf_gold_user_dtu
),
tmp_stats AS (
    SELECT COUNT(*)::BIGINT AS row_count, MAX(date) AS max_date
    FROM analytics_gold.mf_gold_user_dtu_tmp
),
incr_stats AS (
    SELECT COUNT(*)::BIGINT AS row_count, MAX(date) AS max_date
    FROM analytics_gold.mf_gold_user_dtu_tmp t
    CROSS JOIN params p
    WHERE t.date >= p.ist_from
),
prod_window AS (
    SELECT COUNT(*)::BIGINT AS row_count
    FROM analytics_gold.mf_gold_user_dtu p
    CROSS JOIN params pr
    WHERE p.date BETWEEN pr.ist_from AND pr.ist_through
),
dup_check AS (
    SELECT COUNT(*)::BIGINT AS dup_key_groups
    FROM (
        SELECT date, COUNT(*) AS c
        FROM analytics_gold.mf_gold_user_dtu_tmp
        GROUP BY 1
        HAVING COUNT(*) > 1
    ) d
),
null_check AS (
    SELECT COUNT(*)::BIGINT AS null_violations
    FROM analytics_gold.mf_gold_user_dtu_tmp
    WHERE date IS NULL OR updated_at IS NULL
),
t1_check AS (
    SELECT COUNT(*)::BIGINT AS missing_t_minus_1
    FROM (
        SELECT 1
        WHERE NOT EXISTS (
            SELECT 1
            FROM analytics_gold.mf_gold_user_dtu_tmp
            WHERE date = (SELECT ist_through FROM params)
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
        t1.missing_t_minus_1,
        (t.row_count > 0) AS rule1_row_count_gt_zero,
        (t.max_date >= COALESCE(pr.max_date, DATE '1900-01-01')) AS rule2_max_date_not_regressed,
        (t.row_count >= COALESCE(pr.row_count, 0) * 0.90) AS rule3_row_variance,
        (t.max_date >= (SELECT ist_through FROM params)) AS rule4_freshness,
        (d.dup_key_groups = 0) AS rule5_no_duplicates,
        (n.null_violations = 0) AS rule6_no_null_keys,
        (t1.missing_t_minus_1 = 0) AS rule7_t_minus_1_present,
        (i.row_count > 0) AS rule8_incr_window_gt_zero
    FROM prod_stats pr
    CROSS JOIN tmp_stats t
    CROSS JOIN incr_stats i
    CROSS JOIN prod_window pw
    CROSS JOIN dup_check d
    CROSS JOIN null_check n
    CROSS JOIN t1_check t1
)
SELECT
    'mf_gold_user_dtu'::VARCHAR(128) AS target_table,
    GETDATE() AS validated_at,
    prod_row_count,
    tmp_row_count,
    prod_window_row_count,
    incr_row_count,
    prod_max_date,
    tmp_max_date,
    dup_key_groups,
    null_violations,
    missing_t_minus_1,
    rule1_row_count_gt_zero,
    rule2_max_date_not_regressed,
    rule3_row_variance,
    rule4_freshness,
    rule5_no_duplicates,
    rule6_no_null_keys,
    rule7_t_minus_1_present,
    rule8_incr_window_gt_zero,
    (
        rule1_row_count_gt_zero
        AND rule2_max_date_not_regressed
        AND rule3_row_variance
        AND rule4_freshness
        AND rule5_no_duplicates
        AND rule6_no_null_keys
        AND rule7_t_minus_1_present
        AND rule8_incr_window_gt_zero
    ) AS swap_allowed,
    CASE
        WHEN (
            rule1_row_count_gt_zero
            AND rule2_max_date_not_regressed
            AND rule3_row_variance
            AND rule4_freshness
            AND rule5_no_duplicates
            AND rule6_no_null_keys
            AND rule7_t_minus_1_present
            AND rule8_incr_window_gt_zero
        ) THEN 'PASS'
        ELSE 'FAIL'
    END AS overall_status,
    TRIM(BOTH '; ' FROM
        CASE WHEN NOT rule1_row_count_gt_zero THEN 'rule1: tmp row count is zero;' ELSE '' END
        || CASE WHEN NOT rule2_max_date_not_regressed THEN 'rule2: tmp max date older than prod;' ELSE '' END
        || CASE WHEN NOT rule3_row_variance THEN 'rule3: merged row count below 90% of prod;' ELSE '' END
        || CASE WHEN NOT rule4_freshness THEN 'rule4: max(date) < IST today-1;' ELSE '' END
        || CASE WHEN NOT rule5_no_duplicates THEN 'rule5: duplicate date keys;' ELSE '' END
        || CASE WHEN NOT rule6_no_null_keys THEN 'rule6: null date or updated_at;' ELSE '' END
        || CASE WHEN NOT rule7_t_minus_1_present THEN 'rule7: missing T-1 date row;' ELSE '' END
        || CASE WHEN NOT rule8_incr_window_gt_zero THEN 'rule8: zero rows in 7-day window;' ELSE '' END
    ) AS failure_reasons
FROM rules;

DROP TABLE IF EXISTS analytics_gold._swap_gate_mf_gold_user_dtu;

CALL analytics_gold.sp_etl_atomic_swap(CAST('mf_gold_user_dtu' AS VARCHAR));
ANALYZE analytics_gold.mf_gold_user_dtu;

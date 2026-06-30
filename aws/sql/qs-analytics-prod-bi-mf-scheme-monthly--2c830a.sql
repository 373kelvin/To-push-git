-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mf_scheme_monthly
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mf_scheme_monthly
-- fetched_at: 2026-06-30 04:17:15
--
-- Redash 22691 | analytics_gold.mf_scheme_monthly
-- Pattern: incremental 2-month IST rebuild → merge with history → validate → atomic swap
-- Rebuilds current month + last month; retains prod rows with date < last-month start
-- Date column: date | Business key: (date, isin) | Freshness: max(date) >= month of T-1
-- Row variance: 90% on full merged row count | SORTKEY(date, isin)

DROP TABLE IF EXISTS analytics_gold.mf_scheme_monthly_tmp;

CREATE TABLE analytics_gold.mf_scheme_monthly_tmp
DISTSTYLE AUTO
SORTKEY (date, isin)
AS
WITH params AS (
    SELECT
        CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE AS ist_today,
        CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE - 1 AS ist_through,
        DATE_TRUNC('month', DATEADD(month, -1, CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE))::DATE AS month_from,
        DATE_TRUNC('month', CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE)::DATE AS month_through
),
finance_base AS (
    SELECT
        DATE_TRUNC('month', CONVERT_TIMEZONE('Asia/Kolkata', t.transaction_date)::DATE)::DATE AS month_date,
        t.transaction_date,
        t.pm_transaction_id,
        t.pm_transaction_type,
        t.pm_investment_type,
        t.sip_frequency,
        t.mf_sip_entity,
        t.amount,
        t.isin
    FROM mf_transaction.mf_transaction t
    CROSS JOIN params p
    WHERE t.pm_transaction_status IN ('SUCCESS', 'UPLOADED', 'AMOUNTCREDITED')
      AND CONVERT_TIMEZONE('Asia/Kolkata', t.transaction_date)::DATE <= p.ist_through
      AND DATE_TRUNC('month', CONVERT_TIMEZONE('Asia/Kolkata', t.transaction_date)::DATE)::DATE
          BETWEEN p.month_from AND p.month_through
      AND (
            (t.pm_transaction_type = 'PURCHASE'
             AND t.pm_investment_type IN ('SIP', 'LUMPSUM'))
         OR t.pm_transaction_type IN ('NORMAL_REDEEM', 'INSTANT_REDEEM')
      )
),
classified AS (
    SELECT
        f.month_date,
        f.isin,
        f.transaction_date,
        CASE WHEN f.pm_transaction_type = 'PURCHASE' THEN f.amount ELSE 0 END AS inflow_amt,
        CASE WHEN f.pm_transaction_type IN ('NORMAL_REDEEM', 'INSTANT_REDEEM') THEN f.amount ELSE 0 END AS outflow_amt,
        CASE
            WHEN f.pm_transaction_type = 'PURCHASE'
             AND f.pm_investment_type = 'SIP'
             AND f.sip_frequency = 'DAILY'
            THEN f.amount ELSE 0
        END AS daily_amt,
        CASE
            WHEN f.pm_transaction_type = 'PURCHASE'
             AND f.pm_investment_type = 'SIP'
             AND u.special_type = 'WEEKLY'
            THEN f.amount ELSE 0
        END AS weekly_amt,
        CASE
            WHEN f.pm_transaction_type = 'PURCHASE'
             AND f.pm_investment_type = 'SIP'
             AND f.sip_frequency = 'MONTHLY'
             AND (u.special_type IS NULL OR u.special_type <> 'WEEKLY')
            THEN f.amount ELSE 0
        END AS monthly_amt,
        CASE
            WHEN f.pm_transaction_type = 'PURCHASE'
             AND f.pm_investment_type = 'LUMPSUM'
            THEN f.amount ELSE 0
        END AS lumpsum_amt,
        CASE
            WHEN f.pm_transaction_type IN ('NORMAL_REDEEM', 'INSTANT_REDEEM')
            THEN f.amount ELSE 0
        END AS redemption_amt
    FROM finance_base f
    LEFT JOIN mf_transaction.mf_user_sip u ON f.mf_sip_entity = u.id
),
incremental_rows AS (
    SELECT
        month_date::DATE AS date,
        UPPER(isin) AS isin,
        SUM(inflow_amt) AS inflow,
        SUM(outflow_amt) AS outflow,
        SUM(inflow_amt + outflow_amt) AS gmv,
        SUM(daily_amt) AS daily,
        SUM(weekly_amt) AS weekly,
        SUM(monthly_amt) AS monthly,
        SUM(lumpsum_amt) AS lumpsum,
        SUM(redemption_amt) AS redemption,
        GETDATE() + INTERVAL '5 hours 30 minutes' AS updated_at
    FROM classified
    GROUP BY 1, 2
)
SELECT
    h.date,
    h.isin,
    h.inflow,
    h.outflow,
    h.gmv,
    h.daily,
    h.weekly,
    h.monthly,
    h.lumpsum,
    h.redemption,
    h.updated_at
FROM analytics_gold.mf_scheme_monthly h
CROSS JOIN params p
WHERE h.date < p.month_from
UNION ALL
SELECT
    date,
    isin,
    inflow,
    outflow,
    gmv,
    daily,
    weekly,
    monthly,
    lumpsum,
    redemption,
    updated_at
FROM incremental_rows;

DROP TABLE IF EXISTS analytics_team._swap_gate_mf_scheme_monthly;

CREATE TABLE analytics_team._swap_gate_mf_scheme_monthly AS
WITH
params AS (
    SELECT
        CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE - 1 AS ist_through,
        DATE_TRUNC('month', DATEADD(month, -1, CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE))::DATE AS month_from,
        DATE_TRUNC('month', CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE)::DATE AS month_through
),
prod_stats AS (
    SELECT COUNT(*)::BIGINT AS row_count, MAX(date) AS max_date
    FROM analytics_gold.mf_scheme_monthly
),
tmp_stats AS (
    SELECT COUNT(*)::BIGINT AS row_count, MAX(date) AS max_date
    FROM analytics_gold.mf_scheme_monthly_tmp
),
incr_stats AS (
    SELECT COUNT(*)::BIGINT AS row_count, MAX(date) AS max_date
    FROM analytics_gold.mf_scheme_monthly_tmp t
    CROSS JOIN params p
    WHERE t.date >= p.month_from
),
prod_window AS (
    SELECT COUNT(*)::BIGINT AS row_count
    FROM analytics_gold.mf_scheme_monthly p
    CROSS JOIN params pr
    WHERE p.date BETWEEN pr.month_from AND pr.month_through
),
dup_check AS (
    SELECT COUNT(*)::BIGINT AS dup_key_groups
    FROM (
        SELECT date, isin, COUNT(*) AS c
        FROM analytics_gold.mf_scheme_monthly_tmp
        GROUP BY 1, 2
        HAVING COUNT(*) > 1
    ) d
),
null_check AS (
    SELECT COUNT(*)::BIGINT AS null_violations
    FROM analytics_gold.mf_scheme_monthly_tmp
    WHERE date IS NULL OR isin IS NULL OR updated_at IS NULL
),
sanity_check AS (
    SELECT COUNT(*)::BIGINT AS bad_flow
    FROM analytics_gold.mf_scheme_monthly_tmp
    WHERE gmv < -0.01 OR inflow < -0.01 OR outflow < -0.01
),
prod_bad AS (
    SELECT COUNT(*)::BIGINT AS prod_bad_flow
    FROM analytics_gold.mf_scheme_monthly
    WHERE gmv < -0.01 OR inflow < -0.01 OR outflow < -0.01
),
current_month_check AS (
    SELECT COUNT(*)::BIGINT AS missing_current_month
    FROM (
        SELECT 1
        WHERE NOT EXISTS (
            SELECT 1
            FROM analytics_gold.mf_scheme_monthly_tmp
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
        s.bad_flow,
        pb.prod_bad_flow,
        cm.missing_current_month,
        (t.row_count > 0) AS rule1_row_count_gt_zero,
        (t.max_date >= COALESCE(pr.max_date, DATE '1900-01-01')) AS rule2_max_date_not_regressed,
        (t.row_count >= COALESCE(pr.row_count, 0) * 0.90) AS rule3_row_variance,
        (t.max_date >= (SELECT month_through FROM params)) AS rule4_freshness,
        (d.dup_key_groups = 0) AS rule5_no_duplicates,
        (n.null_violations = 0) AS rule6_no_null_keys,
        (s.bad_flow = 0 OR s.bad_flow <= pb.prod_bad_flow) AS rule7_sanity,
        (i.row_count > 0) AS rule8_incr_window_gt_zero,
        (cm.missing_current_month = 0) AS rule9_current_month_present
    FROM prod_stats pr
    CROSS JOIN tmp_stats t
    CROSS JOIN incr_stats i
    CROSS JOIN prod_window pw
    CROSS JOIN dup_check d
    CROSS JOIN null_check n
    CROSS JOIN sanity_check s
    CROSS JOIN prod_bad pb
    CROSS JOIN current_month_check cm
)
SELECT
    'mf_scheme_monthly'::VARCHAR(128) AS target_table,
    GETDATE() AS validated_at,
    prod_row_count,
    tmp_row_count,
    prod_window_row_count,
    incr_row_count,
    prod_max_date,
    tmp_max_date,
    dup_key_groups,
    null_violations,
    bad_flow,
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
        || CASE WHEN NOT rule5_no_duplicates THEN 'rule5: duplicate (date, isin);' ELSE '' END
        || CASE WHEN NOT rule6_no_null_keys THEN 'rule6: null date/isin/updated_at;' ELSE '' END
        || CASE WHEN NOT rule7_sanity THEN 'rule7: negative flow amounts;' ELSE '' END
        || CASE WHEN NOT rule8_incr_window_gt_zero THEN 'rule8: zero rows in 2-month window;' ELSE '' END
        || CASE WHEN NOT rule9_current_month_present THEN 'rule9: missing current-month rows;' ELSE '' END
    ) AS failure_reasons
FROM rules;

DROP TABLE IF EXISTS analytics_gold._swap_gate_mf_scheme_monthly;

CALL analytics_gold.sp_etl_atomic_swap(CAST('mf_scheme_monthly' AS VARCHAR));
ANALYZE analytics_gold.mf_scheme_monthly;

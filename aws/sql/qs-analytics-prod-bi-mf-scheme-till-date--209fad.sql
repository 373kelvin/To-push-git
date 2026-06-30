-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mf_scheme_till_date
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mf_scheme_till_date
-- fetched_at: 2026-06-30 04:17:47
--
-- Redash 22690 | analytics_gold.mf_scheme_till_date
-- Pattern: CTAS _tmp → validate → atomic swap
-- Snapshot table: no date grain | Business key: scheme_code | Data through IST T-1
-- Row variance: 85% | SORTKEY(scheme_code) | Asia/Kolkata date cutoff

DROP TABLE IF EXISTS analytics_gold.mf_scheme_till_date_tmp;

CREATE TABLE analytics_gold.mf_scheme_till_date_tmp
DISTSTYLE AUTO
SORTKEY (scheme_code)
AS
WITH params AS (
    SELECT CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE - 1 AS ist_through
),
finance_base AS (
    SELECT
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
      AND (
            (t.pm_transaction_type = 'PURCHASE'
             AND t.pm_investment_type IN ('SIP', 'LUMPSUM'))
         OR t.pm_transaction_type IN ('NORMAL_REDEEM', 'INSTANT_REDEEM')
      )
),
txn_watermark AS (
    SELECT GETDATE() + INTERVAL '5 hours 30 minutes' AS updated_at
),
classified AS (
    SELECT
        f.isin,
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
agg AS (
    SELECT
        isin AS scheme_code,
        SUM(inflow_amt) AS inflow,
        SUM(outflow_amt) AS outflow,
        SUM(inflow_amt + outflow_amt) AS gmv,
        SUM(daily_amt) AS daily,
        SUM(weekly_amt) AS weekly,
        SUM(monthly_amt) AS monthly,
        SUM(lumpsum_amt) AS lumpsum,
        SUM(redemption_amt) AS redemption
    FROM classified
    GROUP BY 1
)
SELECT
    a.scheme_code,
    a.inflow,
    a.outflow,
    a.gmv,
    a.daily,
    a.weekly,
    a.monthly,
    a.lumpsum,
    a.redemption,
    w.updated_at
FROM agg a
CROSS JOIN txn_watermark w;

DROP TABLE IF EXISTS analytics_team._swap_gate_mf_scheme_till_date;

CREATE TABLE analytics_team._swap_gate_mf_scheme_till_date AS
WITH
params AS (
    SELECT CONVERT_TIMEZONE('Asia/Kolkata', GETDATE())::DATE - 1 AS ist_through
),
prod_stats AS (
    SELECT
        COUNT(*)::BIGINT AS row_count,
        MAX(updated_at) AS max_updated_at
    FROM analytics_gold.mf_scheme_till_date
),
tmp_stats AS (
    SELECT
        COUNT(*)::BIGINT AS row_count,
        MAX(updated_at) AS max_updated_at
    FROM analytics_gold.mf_scheme_till_date_tmp
),
dup_check AS (
    SELECT COUNT(*)::BIGINT AS dup_key_groups
    FROM (
        SELECT scheme_code, COUNT(*) AS c
        FROM analytics_gold.mf_scheme_till_date_tmp
        GROUP BY 1
        HAVING COUNT(*) > 1
    ) d
),
null_check AS (
    SELECT COUNT(*)::BIGINT AS null_violations
    FROM analytics_gold.mf_scheme_till_date_tmp
    WHERE scheme_code IS NULL OR updated_at IS NULL
),
sanity_check AS (
    SELECT COUNT(*)::BIGINT AS bad_gmv
    FROM analytics_gold.mf_scheme_till_date_tmp
    WHERE gmv < 0 OR inflow < 0 OR outflow < 0
),
rules AS (
    SELECT
        p.row_count AS prod_row_count,
        t.row_count AS tmp_row_count,
        p.max_updated_at AS prod_max_updated_at,
        t.max_updated_at AS tmp_max_updated_at,
        d.dup_key_groups,
        n.null_violations,
        s.bad_gmv,
        (t.row_count > 0) AS rule1_row_count_gt_zero,
        (t.max_updated_at >= COALESCE(p.max_updated_at, TIMESTAMP '1900-01-01')) AS rule2_watermark_not_regressed,
        (t.row_count >= COALESCE(p.row_count, 0) * 0.85) AS rule3_row_variance,
        (t.max_updated_at::DATE >= (SELECT ist_through FROM params)) AS rule4_freshness,
        (d.dup_key_groups = 0) AS rule5_no_duplicates,
        (n.null_violations = 0) AS rule6_no_null_keys,
        (s.bad_gmv = 0) AS rule7_sanity
    FROM prod_stats p
    CROSS JOIN tmp_stats t
    CROSS JOIN dup_check d
    CROSS JOIN null_check n
    CROSS JOIN sanity_check s
)
SELECT
    'mf_scheme_till_date'::VARCHAR(128) AS target_table,
    GETDATE() AS validated_at,
    prod_row_count,
    tmp_row_count,
    prod_max_updated_at,
    tmp_max_updated_at,
    dup_key_groups,
    null_violations,
    bad_gmv,
    rule1_row_count_gt_zero,
    rule2_watermark_not_regressed,
    rule3_row_variance,
    rule4_freshness,
    rule5_no_duplicates,
    rule6_no_null_keys,
    rule7_sanity,
    (
        rule1_row_count_gt_zero
        AND rule2_watermark_not_regressed
        AND rule3_row_variance
        AND rule4_freshness
        AND rule5_no_duplicates
        AND rule6_no_null_keys
        AND rule7_sanity
    ) AS swap_allowed,
    CASE
        WHEN (
            rule1_row_count_gt_zero
            AND rule2_watermark_not_regressed
            AND rule3_row_variance
            AND rule4_freshness
            AND rule5_no_duplicates
            AND rule6_no_null_keys
            AND rule7_sanity
        ) THEN 'PASS'
        ELSE 'FAIL'
    END AS overall_status,
    TRIM(BOTH '; ' FROM
        CASE WHEN NOT rule1_row_count_gt_zero THEN 'rule1: tmp row count is zero;' ELSE '' END
        || CASE WHEN NOT rule2_watermark_not_regressed THEN 'rule2: updated_at regressed;' ELSE '' END
        || CASE WHEN NOT rule3_row_variance THEN 'rule3: row count below 85% of prod;' ELSE '' END
        || CASE WHEN NOT rule4_freshness THEN 'rule4: updated_at older than T-1;' ELSE '' END
        || CASE WHEN NOT rule5_no_duplicates THEN 'rule5: duplicate scheme_code;' ELSE '' END
        || CASE WHEN NOT rule6_no_null_keys THEN 'rule6: null scheme_code or updated_at;' ELSE '' END
        || CASE WHEN NOT rule7_sanity THEN 'rule7: negative inflow/outflow/gmv;' ELSE '' END
    ) AS failure_reasons
FROM rules;

DROP TABLE IF EXISTS analytics_gold._swap_gate_mf_scheme_till_date;

CALL analytics_gold.sp_etl_atomic_swap(CAST('mf_scheme_till_date' AS VARCHAR));
ANALYZE analytics_gold.mf_scheme_till_date;

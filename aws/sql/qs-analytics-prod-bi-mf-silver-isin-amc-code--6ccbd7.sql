-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mf_silver_isin_amc_code
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mf_silver_isin_amc_code
-- fetched_at: 2026-06-30 04:18:00
--
BEGIN;

TRUNCATE TABLE analytics_silver.mf_silver_isin_amc_code;

INSERT INTO analytics_silver.mf_silver_isin_amc_code
(
isin,
amc_code,
updated_at
)
SELECT DISTINCT
UPPER(TRIM(isin)) AS isin,
UPPER(TRIM(amc_code)) AS amc_code,
CURRENT_TIMESTAMP AS updated_at
FROM mf_transaction.mf_transaction
WHERE isin IS NOT NULL
AND amc_code IS NOT NULL;

COMMIT;

-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-onboarding_funnel_daily
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-onboarding_funnel_daily
-- fetched_at: 2026-06-30 04:47:40
--
ALTER TABLE mf_paytmmoney.ir_users
ALTER SORTKEY (user_id, readiness_date, financial_product, sub_product);

ALTER TABLE eq_fms.fms_txn
ALTER SORTKEY (customer_id, created_at, fms_txn_type, payment_status);

ALTER TABLE mf_paytmmoney.user_profiles
ALTER SORTKEY (user_id, created_at);

ALTER TABLE mf_transaction.mf_transaction
ALTER SORTKEY (pm_user_id, transaction_date, pm_transaction_type, pm_transaction_status, pm_payment_status);

ALTER TABLE mf_kyc.kyc_field_validation
ALTER SORTKEY (user_id, time_stamp_created, field_name, verification_source);

ALTER TABLE mf_kyc.kyc_user_documents
ALTER SORTKEY (user_id, doc_code_value);

ALTER TABLE eq_summary.order_summary
ALTER SORTKEY (client_id, exch_order_no, good_till_days_date, traded_qty);

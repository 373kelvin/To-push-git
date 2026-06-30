-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mf_sip_bifurcation_daily
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mf_sip_bifurcation_daily
-- fetched_at: 2026-06-30 04:41:24
--
-- 7-DAY INCREMENTAL refresh for analytics_gold.mf_sip_bifurcation_daily (transactional DELETE + INSERT).
-- Only the last 7 days are deleted & rebuilt each run; older days are preserved.
-- Safe to re-run: on failure the transaction rolls back and old data is preserved.
-- active_sips uses the full SIP history (a SIP registered long ago can still be active);
-- dates_cte is limited to the last 7 days so the active_sips cross join stays cheap, and the
-- flow joins (b/c/d) are LEFT-joined to those 7 days, so only recent rows are produced.
begin;
delete from analytics_gold.mf_sip_bifurcation_daily
where dates >= dateadd(day, -6, getdate()::date);

insert into analytics_gold.mf_sip_bifurcation_daily
SELECT
    date(a.dates) dates,
    a.sip_frequency,
    a.payment_sip_type,
    COALESCE(d.new_sips,0) AS new_sips,
    COALESCE(a.active_sips,0) AS active_sips,
    COALESCE(b.sip_transactions,0) AS sip_transactions,
    COALESCE(c.total_deleted_sips,0) AS total_deleted_sips,
    COALESCE(c."3cf_deleted_sips",0) AS "3cf_deleted_sips",
    COALESCE(c.voluntary_deleted_sips,0) AS voluntary_deleted_sips,
    GETDATE() + INTERVAL '5 hours 30 minutes' AS updated_at
FROM (

    WITH dates_cte AS (
        SELECT dateadd(day, -n, getdate()::date) AS dates
        FROM (
            SELECT row_number() OVER () - 1 AS n
            FROM mf_transaction.mf_user_sip
            LIMIT 7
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
                date(created_date) AS sip_deleted_date
            FROM mf_transaction.deleted_user_sip
        ) b
            ON a.id = b.internal_ref_num
    )

    SELECT
        d.dates,
        s.sip_frequency,
        s.payment_sip_type,
        COUNT(DISTINCT s.sip_id) AS active_sips
    FROM dates_cte d
    INNER JOIN sips s
        ON d.dates >= s.sip_registered_date
       AND d.dates <= s.sip_deleted_date
    GROUP BY 1,2,3

) a

LEFT JOIN (

    SELECT
        date(transaction_date) AS dates,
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
    ON a.dates = b.dates
   AND a.sip_frequency = b.sip_frequency
   AND a.payment_sip_type = b.payment_sip_type

LEFT JOIN (

    SELECT
        date(created_date) AS dates,
        COALESCE(special_type, sip_frequency) AS sip_frequency,
        payment_sip_type,
        COUNT(DISTINCT internal_ref_num) AS total_deleted_sips,
        COUNT(
            DISTINCT CASE
                WHEN cxl_reason IN (
                    'Due to 3 Consecutive SIP failures',
                    'Due to 3 Consecutive failures'
                )
                THEN internal_ref_num
            END
        ) AS "3cf_deleted_sips",
        COUNT(
            DISTINCT CASE
                WHEN cxl_reason NOT IN (
                    'Due to 3 Consecutive SIP failures',
                    'Due to 3 Consecutive failures'
                )
                THEN internal_ref_num
            END
        ) AS voluntary_deleted_sips
    FROM mf_transaction.deleted_user_sip a
    LEFT JOIN mf_transaction.mf_user_sip b
        ON a.internal_ref_num = b.id
    GROUP BY 1,2,3

) c
    ON a.dates = c.dates
   AND a.sip_frequency = c.sip_frequency
   AND a.payment_sip_type = c.payment_sip_type

LEFT JOIN (

    SELECT
        sip_registered_date::date AS dates,
        COALESCE(special_type, sip_frequency) AS sip_frequency,
        payment_sip_type,
        COUNT(DISTINCT id) AS new_sips
    FROM mf_transaction.mf_user_sip
    WHERE status IN ('ACTIVE','DELETED')
    GROUP BY 1,2,3

) d
    ON a.dates = d.dates
   AND a.sip_frequency = d.sip_frequency
   AND a.payment_sip_type = d.payment_sip_type

ORDER BY
    1,
    CASE
        WHEN a.sip_frequency = 'DAILY' THEN 1
        WHEN a.sip_frequency = 'WEEKLY' THEN 2
        WHEN a.sip_frequency = 'MONTHLY' THEN 3
        ELSE 4
    END;
commit;
select count(*) as rows_loaded, max(updated_at) as updated_at from analytics_gold.mf_sip_bifurcation_daily;

-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mf_gold_scheme_daily_v1
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mf_gold_scheme_daily_v1
-- fetched_at: 2026-06-30 04:16:17
--
-- drop table analytics_gold.mf_gold_scheme_daily_v1;

-- CREATE TABLE analytics_gold.mf_gold_scheme_daily_v1 AS

truncate table analytics_gold.mf_gold_scheme_daily_v1;

insert into analytics_gold.mf_gold_scheme_daily_v1

WITH txn AS (SELECT
        transaction_date::date AS snapshot_date,
        isin AS scheme_code,
        pm_user_id,
        pm_transaction_type,
        pm_investment_type,
        pm_transaction_id,
        pm_transaction_status,
        amount

    FROM mf_transaction.mf_transaction

    WHERE pm_transaction_status IN (
        'SUCCESS',
        'UPLOADED',
        'AMOUNTCREDITED'
    )
      and transaction_date::date = '2026-01-01'
),

base AS (

    SELECT
        snapshot_date,
        scheme_code,

        /* Gross Inflows */
        SUM(
            CASE
                WHEN pm_transaction_type = 'PURCHASE'
                THEN amount
                ELSE 0
            END
        ) AS scheme_gross_inflows,

        /* Gross Outflows */
        SUM(
            CASE
                WHEN pm_transaction_type IN (
                    'INSTANT_REDEEM',
                    'NORMAL_REDEEM'
                )
                THEN amount
                ELSE 0
            END
        ) AS scheme_gross_outflows,

        /* Unique Investors */
        COUNT(DISTINCT pm_user_id) AS scheme_unique_investors,

        /* Avg Purchase Ticket */
        AVG(
            CASE
                WHEN pm_transaction_type = 'PURCHASE'
                THEN amount
            END
        ) AS scheme_avg_ticket,

        /* Purchase Count */
        COUNT(DISTINCT CASE
            WHEN pm_transaction_type = 'PURCHASE'
            THEN pm_transaction_id
        END) AS scheme_purchase_count,

        /* Redemption Count */
        COUNT(DISTINCT CASE
            WHEN pm_transaction_type IN (
                'INSTANT_REDEEM',
                'NORMAL_REDEEM'
            )
            THEN pm_transaction_id
        END) AS scheme_redemption_count,

        /* Lumpsum Share */
        SUM(
            CASE
                WHEN pm_transaction_type = 'PURCHASE'
                 AND pm_investment_type = 'LUMPSUM'
                THEN amount
                ELSE 0
            END
        )::float

        / NULLIF(

            SUM(
                CASE
                    WHEN pm_transaction_type = 'PURCHASE'
                    THEN amount
                    ELSE 0
                END
            ),0

        ) AS scheme_lumpsum_share,

        /* SIP Book Size */
        SUM(
            CASE
                WHEN pm_transaction_type = 'PURCHASE'
                 AND pm_investment_type = 'SIP'
                THEN amount
                ELSE 0
            END
        ) AS scheme_sip_book_size

    FROM txn
    GROUP BY 1,2
),

first_txn AS (

    SELECT
        pm_user_id,
        isin AS scheme_code,
        MIN(transaction_date::date) AS first_txn_date

    FROM mf_transaction.mf_transaction

    WHERE pm_transaction_status IN (
        'SUCCESS',
        'UPLOADED',
        'AMOUNTCREDITED'
    )

    GROUP BY 1,2
),

new_investors AS (

    SELECT
        first_txn_date AS snapshot_date,
        scheme_code,
        COUNT(DISTINCT pm_user_id) AS scheme_new_investors

    FROM first_txn
    GROUP BY 1,2
)
SELECT
    a.snapshot_date,
    a.scheme_code,
    /* Net Inflows */
    a.scheme_gross_inflows - a.scheme_gross_outflows AS scheme_net_inflows,

    a.scheme_gross_inflows,
    a.scheme_gross_outflows,

    a.scheme_sip_book_size,

    a.scheme_unique_investors,

    COALESCE(
        b.scheme_new_investors,
        0
    ) AS scheme_new_investors,

    a.scheme_avg_ticket,

    a.scheme_purchase_count,

    a.scheme_redemption_count,

    a.scheme_lumpsum_share

FROM base a

LEFT JOIN new_investors b
    ON a.snapshot_date = b.snapshot_date
   AND a.scheme_code = b.scheme_code

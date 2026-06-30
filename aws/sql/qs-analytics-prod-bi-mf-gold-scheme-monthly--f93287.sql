-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-mf_gold_scheme_monthly
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-mf_gold_scheme_monthly
-- fetched_at: 2026-06-30 04:16:23
--
truncate table analytics_gold.mf_gold_scheme_monthly;

insert into analytics_gold.mf_gold_scheme_monthly
WITH txn AS (

    SELECT
        date_trunc('month', transaction_date)::date AS snapshot_month,
        isin AS scheme_code,
        pm_user_id,
        pm_transaction_type,
        pm_investment_type,
        pm_transaction_id,
        pm_transaction_status,
        amount,

        /* First transaction month for user in scheme */
        date_trunc(
            'month',
            MIN(transaction_date) OVER (
                PARTITION BY pm_user_id, isin
            )
        )::date AS first_txn_month

    FROM mf_transaction.mf_transaction

    WHERE pm_transaction_status IN (
        'SUCCESS',
        'UPLOADED',
        'AMOUNTCREDITED'
    )
    --   AND pm_transaction_id NOT LIKE 'E%'
),

base AS (

    SELECT
        snapshot_month,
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

        /* Net Inflows */
        SUM(
            CASE
                WHEN pm_transaction_type = 'PURCHASE'
                THEN amount

                WHEN pm_transaction_type IN (
                    'INSTANT_REDEEM',
                    'NORMAL_REDEEM'
                )
                THEN -amount

                ELSE 0
            END
        ) AS scheme_net_inflows,

        /* Unique Investors */
        COUNT(DISTINCT pm_user_id) AS scheme_unique_investors,

        /* New Investors */
        COUNT(DISTINCT CASE
            WHEN first_txn_month = snapshot_month
            THEN pm_user_id
        END) AS scheme_new_investors,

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

        /* SIP Amount */
        SUM(
            CASE
                WHEN pm_transaction_type = 'PURCHASE'
                 AND pm_investment_type = 'SIP'
                THEN amount
                ELSE 0
            END
        ) AS scheme_sip_book_size,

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
            ),
            0
        ) AS scheme_lumpsum_share

    FROM txn

    GROUP BY 1,2
)

SELECT *
FROM base
ORDER BY snapshot_month DESC, scheme_code

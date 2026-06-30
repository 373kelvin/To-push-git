-- Redash query export
-- id: 21429
-- name: VIEW prt_trading_days_rnk
-- created_at: 2026-03-16T16:47:29.213Z
-- updated_at: 2026-03-19T04:24:30.489Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
CREATE OR REPLACE VIEW analytics_team.prt_trading_days_rnk AS
SELECT
      DATE(order_date)                                    AS trade_dt
    , TO_CHAR(DATE(order_date), 'yyyy-mm')                AS mnth
    , ROW_NUMBER() OVER (
        PARTITION BY TO_CHAR(DATE(order_date), 'yyyy-mm')
        ORDER BY DATE(order_date)
      )                                                   AS rnk
FROM analytics_team.user_wise_brokerage_daily_v2
where total_brokerage is not null 
GROUP BY 1, 2
ORDER BY 1, 2;

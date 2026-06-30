-- Redash query export
-- id: 22146
-- name: mismatches bw ebu4 newv3 & evertraded behaviour 4
-- created_at: 2026-04-24T08:21:30.803Z
-- updated_at: 2026-04-24T08:21:30.803Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT
    a.user_id,

    -- Mismatch Summary
    TRIM(
        CASE WHEN a.first_trade_date           != e.first_trade_date           THEN 'first_trade_date, '           ELSE '' END ||
        CASE WHEN a.last_trade_date            != e.last_trade_date            THEN 'last_trade_date, '            ELSE '' END ||
        CASE WHEN a.eq_last_trade_date         != e.eq_last_trade_date         THEN 'eq_last_trade_date, '         ELSE '' END ||
        CASE WHEN a.fo_last_trade_date         != e.fo_last_trade_date         THEN 'fo_last_trade_date, '         ELSE '' END ||
        CASE WHEN a.first_mf_transacted        != e.first_mf_transacted        THEN 'first_mf_transacted, '        ELSE '' END ||
        CASE WHEN a.last_mf_transacted         != e.last_mf_transacted         THEN 'last_mf_transacted, '         ELSE '' END ||
        CASE WHEN a.dormant_dt                 != e.dormant_dt                 THEN 'dormant_dt, '                 ELSE '' END ||
        CASE WHEN a.rekyc_init                 != e.rekyc_init                 THEN 'rekyc_init, '                 ELSE '' END ||
        CASE WHEN a.rekyc_dt                   != e.rekyc_dt                   THEN 'rekyc_dt, '                   ELSE '' END ||
        CASE WHEN a.eq_aum                     != e.eq_aum                     THEN 'eq_aum, '                     ELSE '' END ||
        CASE WHEN a.mf_aum                     != e.mf_aum                     THEN 'mf_aum, '                     ELSE '' END ||
        CASE WHEN a.nps_aum                    != e.nps_aum                    THEN 'nps_aum, '                    ELSE '' END ||
        CASE WHEN a.stocks                     != e.stocks                     THEN 'stocks, '                     ELSE '' END ||
        CASE WHEN a.eq_orders_10d              != e.eq_orders_10d              THEN 'eq_orders_10d, '              ELSE '' END ||
        CASE WHEN a.eq_orders_30d              != e.eq_orders_30d              THEN 'eq_orders_30d, '              ELSE '' END ||
        CASE WHEN a.eq_orders_60d              != e.eq_orders_60d              THEN 'eq_orders_60d, '              ELSE '' END ||
        CASE WHEN a.eq_orders_90d              != e.eq_orders_90d              THEN 'eq_orders_90d, '              ELSE '' END ||
        CASE WHEN a.eq_orders_after_90d        != e.eq_orders_after_90d        THEN 'eq_orders_after_90d, '        ELSE '' END ||
        CASE WHEN a.eq_orders                  != e.eq_orders                  THEN 'eq_orders, '                  ELSE '' END ||
        CASE WHEN a.lm_eq_orders               != e.lm_eq_orders               THEN 'lm_eq_orders, '               ELSE '' END ||
        CASE WHEN a.cm_eq_orders               != e.cm_eq_orders               THEN 'cm_eq_orders, '               ELSE '' END ||
        CASE WHEN a.fo_orders_10d              != e.fo_orders_10d              THEN 'fo_orders_10d, '              ELSE '' END ||
        CASE WHEN a.fo_orders_30d              != e.fo_orders_30d              THEN 'fo_orders_30d, '              ELSE '' END ||
        CASE WHEN a.fo_orders_60d              != e.fo_orders_60d              THEN 'fo_orders_60d, '              ELSE '' END ||
        CASE WHEN a.fo_orders_90d              != e.fo_orders_90d              THEN 'fo_orders_90d, '              ELSE '' END ||
        CASE WHEN a.fo_orders_after_90d        != e.fo_orders_after_90d        THEN 'fo_orders_after_90d, '        ELSE '' END ||
        CASE WHEN a.fo_orders                  != e.fo_orders                  THEN 'fo_orders, '                  ELSE '' END ||
        CASE WHEN a.lm_fo_orders               != e.lm_fo_orders               THEN 'lm_fo_orders, '               ELSE '' END ||
        CASE WHEN a.cm_fo_orders               != e.cm_fo_orders               THEN 'cm_fo_orders, '               ELSE '' END ||
        CASE WHEN a.int_orders_10d             != e.int_orders_10d             THEN 'int_orders_10d, '             ELSE '' END ||
        CASE WHEN a.int_orders_30d             != e.int_orders_30d             THEN 'int_orders_30d, '             ELSE '' END ||
        CASE WHEN a.int_orders_60d             != e.int_orders_60d             THEN 'int_orders_60d, '             ELSE '' END ||
        CASE WHEN a.int_orders_90d             != e.int_orders_90d             THEN 'int_orders_90d, '             ELSE '' END ||
        CASE WHEN a.int_orders_after_90d       != e.int_orders_after_90d       THEN 'int_orders_after_90d, '       ELSE '' END ||
        CASE WHEN a.cash_orders_10d            != e.cash_orders_10d            THEN 'cash_orders_10d, '            ELSE '' END ||
        CASE WHEN a.cash_orders_30d            != e.cash_orders_30d            THEN 'cash_orders_30d, '            ELSE '' END ||
        CASE WHEN a.cash_orders_60d            != e.cash_orders_60d            THEN 'cash_orders_60d, '            ELSE '' END ||
        CASE WHEN a.cash_orders_90d            != e.cash_orders_90d            THEN 'cash_orders_90d, '            ELSE '' END ||
        CASE WHEN a.cash_orders_after_90d      != e.cash_orders_after_90d      THEN 'cash_orders_after_90d, '      ELSE '' END ||
        CASE WHEN a.lm_pl                      != e.lm_pl                      THEN 'lm_pl, '                      ELSE '' END ||
        CASE WHEN a.ov_pl                      != e.ov_pl                      THEN 'ov_pl, '                      ELSE '' END ||
        CASE WHEN a.mf_txncted                 != e.mf_txncted                 THEN 'mf_txncted, '                 ELSE '' END ||
        CASE WHEN a.active_sip                 != e.active_sip                 THEN 'active_sip, '                 ELSE '' END ||
        CASE WHEN a.last_ipo_date              != e.last_ipo_date              THEN 'last_ipo_date, '              ELSE '' END ||
        CASE WHEN a.pml_class                  != e.pml_class                  THEN 'pml_class, '                  ELSE '' END ||
        CASE WHEN a.last_visited_date          != e.last_visited_date          THEN 'last_visited_date, '          ELSE '' END ||
        CASE WHEN a.channel                    != e.channel                    THEN 'channel, '                    ELSE '' END ||
        CASE WHEN a.bond_holdings              != e.bond_holdings              THEN 'bond_holdings, '              ELSE '' END ||
        CASE WHEN a.brokerage_10d              != e.brokerage_10d              THEN 'brokerage_10d, '              ELSE '' END ||
        CASE WHEN a.brokerage_30d              != e.brokerage_30d              THEN 'brokerage_30d, '              ELSE '' END ||
        CASE WHEN a.brokerage_60d              != e.brokerage_60d              THEN 'brokerage_60d, '              ELSE '' END ||
        CASE WHEN a.brokerage_90d              != e.brokerage_90d              THEN 'brokerage_90d, '              ELSE '' END ||
        CASE WHEN a.brokerage_after_90d        != e.brokerage_after_90d        THEN 'brokerage_after_90d, '        ELSE '' END ||
        CASE WHEN a.cltv                       != e.cltv                       THEN 'cltv, '                       ELSE '' END ||
        CASE WHEN a.hmt                        != e.hmt                        THEN 'hmt, '                        ELSE '' END ||
        CASE WHEN a.bkge_plan                  != e.bkge_plan                  THEN 'bkge_plan, '                  ELSE '' END ||
        CASE WHEN a.source                     != e.source                     THEN 'source, '                     ELSE '' END ||
        CASE WHEN a.status                     != e.status                     THEN 'status, '                     ELSE '' END ||
        CASE WHEN a.ledger                     != e.ledger                     THEN 'ledger, '                     ELSE '' END ||
        CASE WHEN a.subs_plan_status           != e.subs_plan_status           THEN 'subs_plan_status, '           ELSE '' END ||
        CASE WHEN a.duration                   != e.duration                   THEN 'duration, '                   ELSE '' END ||
        CASE WHEN a.plan_end_date              != e.plan_end_date              THEN 'plan_end_date, '              ELSE '' END ||
        CASE WHEN a.last_sip_date              != e.last_sip_date              THEN 'last_sip_date, '              ELSE '' END ||
        CASE WHEN a.last_margin_value          != e.last_margin_value          THEN 'last_margin_value, '          ELSE '' END ||
        CASE WHEN a.last_funds_added_amt       != e.last_funds_added_amt       THEN 'last_funds_added_amt, '       ELSE '' END ||
        CASE WHEN a.number_of_app_visited30    != e.number_of_app_visited30    THEN 'number_of_app_visited30, '    ELSE '' END ||
        CASE WHEN a.bond_last_date             != e.bond_last_date             THEN 'bond_last_date, '             ELSE '' END ||
        CASE WHEN a.sgb_last_date              != e.sgb_last_date              THEN 'sgb_last_date, '              ELSE '' END ||
        CASE WHEN a.last_elss_date             != e.last_elss_date             THEN 'last_elss_date, '             ELSE '' END ||
        CASE WHEN a.stage                      != e.stage                      THEN 'stage, '                      ELSE '' END ||
        CASE WHEN a.user_type                  != e.user_type                  THEN 'user_type, '                  ELSE '' END ||
        CASE WHEN a.pml_app_active             != e.pml_app_active             THEN 'pml_app_active, '             ELSE '' END 
       -- CASE WHEN a.updated_at                 != e.updated_at                 THEN 'updated_at'                   ELSE '' END
    , ', ') AS mismatched_columns,

    -- Trade Dates
    a.first_trade_date          AS v3_first_trade_date,       e.first_trade_date          AS etb4_first_trade_date,
    a.last_trade_date           AS v3_last_trade_date,        e.last_trade_date           AS etb4_last_trade_date,
    a.eq_last_trade_date        AS v3_eq_last_trade_date,     e.eq_last_trade_date        AS etb4_eq_last_trade_date,
    a.fo_last_trade_date        AS v3_fo_last_trade_date,     e.fo_last_trade_date        AS etb4_fo_last_trade_date,
    a.first_mf_transacted       AS v3_first_mf_transacted,    e.first_mf_transacted       AS etb4_first_mf_transacted,
    a.last_mf_transacted        AS v3_last_mf_transacted,     e.last_mf_transacted        AS etb4_last_mf_transacted,
    a.dormant_dt                AS v3_dormant_dt,             e.dormant_dt                AS etb4_dormant_dt,
    a.rekyc_init                AS v3_rekyc_init,             e.rekyc_init                AS etb4_rekyc_init,
    a.rekyc_dt                  AS v3_rekyc_dt,               e.rekyc_dt                  AS etb4_rekyc_dt,

    -- AUM & Stocks
    a.eq_aum                    AS v3_eq_aum,                 e.eq_aum                    AS etb4_eq_aum,
    a.mf_aum                    AS v3_mf_aum,                 e.mf_aum                    AS etb4_mf_aum,
    a.nps_aum                   AS v3_nps_aum,                e.nps_aum                   AS etb4_nps_aum,
    a.stocks                    AS v3_stocks,                 e.stocks                    AS etb4_stocks,

    -- EQ Orders
    a.eq_orders_10d             AS v3_eq_orders_10d,          e.eq_orders_10d             AS etb4_eq_orders_10d,
    a.eq_orders_30d             AS v3_eq_orders_30d,          e.eq_orders_30d             AS etb4_eq_orders_30d,
    a.eq_orders_60d             AS v3_eq_orders_60d,          e.eq_orders_60d             AS etb4_eq_orders_60d,
    a.eq_orders_90d             AS v3_eq_orders_90d,          e.eq_orders_90d             AS etb4_eq_orders_90d,
    a.eq_orders_after_90d       AS v3_eq_orders_after_90d,    e.eq_orders_after_90d       AS etb4_eq_orders_after_90d,
    a.eq_orders                 AS v3_eq_orders,              e.eq_orders                 AS etb4_eq_orders,
    a.lm_eq_orders              AS v3_lm_eq_orders,           e.lm_eq_orders              AS etb4_lm_eq_orders,
    a.cm_eq_orders              AS v3_cm_eq_orders,           e.cm_eq_orders              AS etb4_cm_eq_orders,

    -- FO Orders
    a.fo_orders_10d             AS v3_fo_orders_10d,          e.fo_orders_10d             AS etb4_fo_orders_10d,
    a.fo_orders_30d             AS v3_fo_orders_30d,          e.fo_orders_30d             AS etb4_fo_orders_30d,
    a.fo_orders_60d             AS v3_fo_orders_60d,          e.fo_orders_60d             AS etb4_fo_orders_60d,
    a.fo_orders_90d             AS v3_fo_orders_90d,          e.fo_orders_90d             AS etb4_fo_orders_90d,
    a.fo_orders_after_90d       AS v3_fo_orders_after_90d,    e.fo_orders_after_90d       AS etb4_fo_orders_after_90d,
    a.fo_orders                 AS v3_fo_orders,              e.fo_orders                 AS etb4_fo_orders,
    a.lm_fo_orders              AS v3_lm_fo_orders,           e.lm_fo_orders              AS etb4_lm_fo_orders,
    a.cm_fo_orders              AS v3_cm_fo_orders,           e.cm_fo_orders              AS etb4_cm_fo_orders,

    -- INT & Cash Orders
    a.int_orders_10d            AS v3_int_orders_10d,         e.int_orders_10d            AS etb4_int_orders_10d,
    a.int_orders_30d            AS v3_int_orders_30d,         e.int_orders_30d            AS etb4_int_orders_30d,
    a.int_orders_60d            AS v3_int_orders_60d,         e.int_orders_60d            AS etb4_int_orders_60d,
    a.int_orders_90d            AS v3_int_orders_90d,         e.int_orders_90d            AS etb4_int_orders_90d,
    a.int_orders_after_90d      AS v3_int_orders_after_90d,   e.int_orders_after_90d      AS etb4_int_orders_after_90d,
    a.cash_orders_10d           AS v3_cash_orders_10d,        e.cash_orders_10d           AS etb4_cash_orders_10d,
    a.cash_orders_30d           AS v3_cash_orders_30d,        e.cash_orders_30d           AS etb4_cash_orders_30d,
    a.cash_orders_60d           AS v3_cash_orders_60d,        e.cash_orders_60d           AS etb4_cash_orders_60d,
    a.cash_orders_90d           AS v3_cash_orders_90d,        e.cash_orders_90d           AS etb4_cash_orders_90d,
    a.cash_orders_after_90d     AS v3_cash_orders_after_90d,  e.cash_orders_after_90d     AS etb4_cash_orders_after_90d,

    -- P&L & MF
    a.lm_pl                     AS v3_lm_pl,                  e.lm_pl                     AS etb4_lm_pl,
    a.ov_pl                     AS v3_ov_pl,                  e.ov_pl                     AS etb4_ov_pl,
    a.mf_txncted                AS v3_mf_txncted,             e.mf_txncted                AS etb4_mf_txncted,
    a.active_sip                AS v3_active_sip,             e.active_sip                AS etb4_active_sip,
    a.last_sip_date             AS v3_last_sip_date,          e.last_sip_date             AS etb4_last_sip_date,
    a.last_ipo_date             AS v3_last_ipo_date,          e.last_ipo_date             AS etb4_last_ipo_date,

    -- Brokerage
    a.brokerage_10d             AS v3_brokerage_10d,          e.brokerage_10d             AS etb4_brokerage_10d,
    a.brokerage_30d             AS v3_brokerage_30d,          e.brokerage_30d             AS etb4_brokerage_30d,
    a.brokerage_60d             AS v3_brokerage_60d,          e.brokerage_60d             AS etb4_brokerage_60d,
    a.brokerage_90d             AS v3_brokerage_90d,          e.brokerage_90d             AS etb4_brokerage_90d,
    a.brokerage_after_90d       AS v3_brokerage_after_90d,    e.brokerage_after_90d       AS etb4_brokerage_after_90d,

    -- User Info
    a.stage                     AS v3_stage,                  e.stage                     AS etb4_stage,
    a.status                    AS v3_status,                 e.status                    AS etb4_status,
    a.user_type                 AS v3_user_type,              e.user_type                 AS etb4_user_type,
    a.channel                   AS v3_channel,                e.channel                   AS etb4_channel,
    a.pml_class                 AS v3_pml_class,              e.pml_class                 AS etb4_pml_class,
    a.source                    AS v3_source,                 e.source                    AS etb4_source,
    a.hmt                       AS v3_hmt,                    e.hmt                       AS etb4_hmt,
    a.cltv                      AS v3_cltv,                   e.cltv                      AS etb4_cltv,
    a.bkge_plan                 AS v3_bkge_plan,              e.bkge_plan                 AS etb4_bkge_plan,
    a.ledger                    AS v3_ledger,                 e.ledger                    AS etb4_ledger,
    a.pml_app_active            AS v3_pml_app_active,         e.pml_app_active            AS etb4_pml_app_active,

    -- Subscription & Plans
    a.subs_plan_status          AS v3_subs_plan_status,       e.subs_plan_status          AS etb4_subs_plan_status,
    a.duration                  AS v3_duration,               e.duration                  AS etb4_duration,
    a.plan_end_date             AS v3_plan_end_date,          e.plan_end_date             AS etb4_plan_end_date,

    -- Other
    a.last_margin_value         AS v3_last_margin_value,      e.last_margin_value         AS etb4_last_margin_value,
    a.last_funds_added_amt      AS v3_last_funds_added_amt,   e.last_funds_added_amt      AS etb4_last_funds_added_amt,
    a.number_of_app_visited30   AS v3_number_of_app_visited30,e.number_of_app_visited30   AS etb4_number_of_app_visited30,
    a.bond_holdings             AS v3_bond_holdings,          e.bond_holdings             AS etb4_bond_holdings,
    a.bond_last_date            AS v3_bond_last_date,         e.bond_last_date            AS etb4_bond_last_date,
    a.sgb_last_date             AS v3_sgb_last_date,          e.sgb_last_date             AS etb4_sgb_last_date,
    a.last_elss_date            AS v3_last_elss_date,         e.last_elss_date            AS etb4_last_elss_date
    --a.updated_at                AS v3_updated_at,             e.updated_at                AS etb4_updated_at

FROM analytics_team.ebu4_new_v3 a
LEFT JOIN analytics_team.ever_traded_users_behavoiour4 e
    ON a.user_id = e.user_id

WHERE
    DATE(a.last_trade_date) != CURRENT_DATE - 4
    AND e.user_id IS NOT NULL

    -- Only return users where at least one column mismatches
    AND (
        a.first_trade_date          != e.first_trade_date
        OR a.last_trade_date        != e.last_trade_date
        OR a.eq_last_trade_date     != e.eq_last_trade_date
        OR a.fo_last_trade_date     != e.fo_last_trade_date
        OR a.first_mf_transacted    != e.first_mf_transacted
        OR a.last_mf_transacted     != e.last_mf_transacted
        OR a.dormant_dt             != e.dormant_dt
        OR a.rekyc_init             != e.rekyc_init
        OR a.rekyc_dt               != e.rekyc_dt
        OR a.eq_aum                 != e.eq_aum
        OR a.mf_aum                 != e.mf_aum
        OR a.nps_aum                != e.nps_aum
        OR a.stocks                 != e.stocks
        OR a.eq_orders_10d          != e.eq_orders_10d
        OR a.eq_orders_30d          != e.eq_orders_30d
        OR a.eq_orders_60d          != e.eq_orders_60d
        OR a.eq_orders_90d          != e.eq_orders_90d
        OR a.eq_orders_after_90d    != e.eq_orders_after_90d
        OR a.eq_orders              != e.eq_orders
        OR a.lm_eq_orders           != e.lm_eq_orders
        OR a.cm_eq_orders           != e.cm_eq_orders
        OR a.fo_orders_10d          != e.fo_orders_10d
        OR a.fo_orders_30d          != e.fo_orders_30d
        OR a.fo_orders_60d          != e.fo_orders_60d
        OR a.fo_orders_90d          != e.fo_orders_90d
        OR a.fo_orders_after_90d    != e.fo_orders_after_90d
        OR a.fo_orders              != e.fo_orders
        OR a.lm_fo_orders           != e.lm_fo_orders
        OR a.cm_fo_orders           != e.cm_fo_orders
        OR a.int_orders_10d         != e.int_orders_10d
        OR a.int_orders_30d         != e.int_orders_30d
        OR a.int_orders_60d         != e.int_orders_60d
        OR a.int_orders_90d         != e.int_orders_90d
        OR a.int_orders_after_90d   != e.int_orders_after_90d
        OR a.cash_orders_10d        != e.cash_orders_10d
        OR a.cash_orders_30d        != e.cash_orders_30d
        OR a.cash_orders_60d        != e.cash_orders_60d
        OR a.cash_orders_90d        != e.cash_orders_90d
        OR a.cash_orders_after_90d  != e.cash_orders_after_90d
        OR a.lm_pl                  != e.lm_pl
        OR a.ov_pl                  != e.ov_pl
        OR a.mf_txncted             != e.mf_txncted
        OR a.active_sip             != e.active_sip
        OR a.last_sip_date          != e.last_sip_date
        OR a.last_ipo_date          != e.last_ipo_date
        OR a.brokerage_10d          != e.brokerage_10d
        OR a.brokerage_30d          != e.brokerage_30d
        OR a.brokerage_60d          != e.brokerage_60d
        OR a.brokerage_90d          != e.brokerage_90d
        OR a.brokerage_after_90d    != e.brokerage_after_90d
        OR a.stage                  != e.stage
        OR a.status                 != e.status
        OR a.user_type              != e.user_type
        OR a.channel                != e.channel
        OR a.pml_class              != e.pml_class
        OR a.source                 != e.source
        OR a.hmt                    != e.hmt
        OR a.cltv                   != e.cltv
        OR a.bkge_plan              != e.bkge_plan
        OR a.ledger                 != e.ledger
        OR a.pml_app_active         != e.pml_app_active
        OR a.subs_plan_status       != e.subs_plan_status
        OR a.duration               != e.duration
        OR a.plan_end_date          != e.plan_end_date
        OR a.last_margin_value      != e.last_margin_value
        OR a.last_funds_added_amt   != e.last_funds_added_amt
        OR a.number_of_app_visited30!= e.number_of_app_visited30
        OR a.bond_holdings          != e.bond_holdings
        OR a.bond_last_date         != e.bond_last_date
        OR a.sgb_last_date          != e.sgb_last_date
        OR a.last_elss_date         != e.last_elss_date
        --OR a.updated_at             != e.updated_at
    )

limit 100000;

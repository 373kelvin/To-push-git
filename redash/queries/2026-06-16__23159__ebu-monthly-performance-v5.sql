-- Redash query export
-- id: 23159
-- name: ebu monthly performance v5
-- created_at: 2026-06-16T12:19:32.837Z
-- updated_at: 2026-06-16T13:04:11.225Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
create or replace view vw_ebu_performance_monthly as 

-- create table analytics_team.ebu_performance_monthly_v5 as 
WITH order_metrics AS (
    SELECT 
        a.months,
        a.new_ebu_base,
        a.aum_range,
        date(date_trunc('month',b.trade_date)) AS activity_date,
        c.channel,
        count(distinct a.user_id) as base_count,
        -- User-level metrics
        COUNT(DISTINCT CASE WHEN b.orders > 0 THEN b.user_id END) AS users_order_initiated,
        COUNT(DISTINCT CASE WHEN b.success_orders > 0 THEN b.user_id END) AS users_order_successful,
        COUNT(DISTINCT CASE WHEN b.main_init > 0 THEN b.user_id END) AS users_order_main_init,
        COUNT(DISTINCT CASE WHEN b.mini_init > 0 THEN b.user_id END) AS users_order_mini_init,
        COUNT(DISTINCT CASE WHEN b.main_success > 0 THEN b.user_id END) AS users_order_main_success,
        COUNT(DISTINCT CASE WHEN b.mini_success > 0 THEN b.user_id END) AS users_order_mini_success,

        -- Order counts
        SUM(b.orders) AS total_orders,
        SUM(b.success_orders) AS total_success_orders,
        SUM(b.main_init) AS total_main_init,
        SUM(b.mini_init) AS total_mini_init,
        SUM(b.main_success) AS total_main_success,
        SUM(b.mini_success) AS total_mini_success,
        SUM(b.SIP_orders) AS SIP_orders,
        SUM(b.success_SIP_orders) AS success_SIP_orders,
        SUM(b.eq_orders) AS eq_orders,
        SUM(b.fo_orders) AS fo_orders,
        SUM(b.success_eq_orders) AS success_eq_orders,
        SUM(b.success_fo_orders) AS success_fo_orders,

        -- Brokerage sums (added)
        SUM(b.brokerage) AS brokerage,
        SUM(b.main_brokerage) AS main_brokerage,
        SUM(b.mini_brokerage) AS mini_brokerage

    FROM (select distinct cast(months as varchar) as months, user_id::varchar, new_ebu_base::varchar,
    
    CASE
        WHEN total_aum <= 1000    THEN '0-1K'
        WHEN total_aum <= 10000   THEN '1K-10K'
        WHEN total_aum <= 100000  THEN '10K-1L'
        WHEN total_aum <= 500000  THEN '1L-5L'
        ELSE '5L+'
    END AS aum_range
    
    
    from  analytics_team.ebu_base_mom_v5_table) a
   left JOIN (
        SELECT 
            client_id AS user_id,
            TO_CHAR(DATE(order_creation_time), 'yyyy-mm') AS months,
            date(date_trunc('month',DATE(order_creation_time))) AS trade_date,

            COUNT(DISTINCT order_no) AS orders,
            COUNT(DISTINCT CASE WHEN traded_qty > 0 THEN order_no END) AS success_orders,
            COUNT(DISTINCT CASE WHEN LOWER(platform_name) NOT LIKE '%paytm%' THEN order_no END) AS main_init,
            COUNT(DISTINCT CASE WHEN LOWER(platform_name) LIKE '%paytm%' THEN order_no END) AS mini_init,
            COUNT(DISTINCT CASE WHEN LOWER(platform_name) NOT LIKE '%paytm%' AND traded_qty > 0 THEN order_no END) AS main_success,
            COUNT(DISTINCT CASE WHEN LOWER(platform_name) LIKE '%paytm%' AND traded_qty > 0 THEN order_no END) AS mini_success,
            COUNT(DISTINCT CASE WHEN platform_name = 'system-gtt' THEN order_no END) AS SIP_orders,
            COUNT(DISTINCT CASE WHEN platform_name = 'system-gtt' and traded_qty > 0 THEN order_no END) AS success_SIP_orders,
            COUNT(DISTINCT CASE WHEN segment = 'E' THEN order_no END) AS eq_orders,
            COUNT(DISTINCT CASE WHEN segment = 'D' THEN order_no END) AS fo_orders,
            COUNT(DISTINCT CASE WHEN segment = 'E' AND traded_qty > 0 THEN order_no END) AS success_eq_orders,
            COUNT(DISTINCT CASE WHEN segment = 'D' AND traded_qty > 0 THEN order_no END) AS success_fo_orders,

            -- Brokerage sums per user/date (joined from trades)
            COALESCE(SUM(c.brokerage), 0) AS brokerage,
            COALESCE(SUM(CASE WHEN LOWER(platform_name) NOT LIKE '%paytm%' THEN c.brokerage ELSE 0 END), 0) AS main_brokerage,
            COALESCE(SUM(CASE WHEN LOWER(platform_name) LIKE '%paytm%' THEN c.brokerage ELSE 0 END), 0) AS mini_brokerage

        FROM eq_summary.order_summary a
        LEFT JOIN (
            SELECT exchange_order_no, brokerage FROM dbo.vw_cls_trade_fno
            UNION ALL
            SELECT exchange_order_no, brokerage FROM dbo.vw_cls_trade
        ) c ON a.exch_order_no = c.exchange_order_no
        WHERE DATE(order_creation_time) >= '2025-04-01'
        GROUP BY client_id, months, trade_date
    ) b 
    ON a.user_id = b.user_id AND a.months = b.months
    left join
    analytics_team.user_level_channel_new_attribution c on a.user_id = c.user_id
    GROUP BY a.months, a.new_ebu_base,a.aum_range, b.trade_date, c.channel

),

visit_metrics AS (SELECT 
        a.months,
        a.new_ebu_base,
        a.aum_range,
        c.channel,  -- <--- Get channel from the new 'c' table
        date(date_trunc('month',b.visit_date)) AS activity_date,
        COUNT(DISTINCT CASE WHEN b.visited_cnt > 0 THEN b.user_id END) AS visited_cnt,
        COUNT(DISTINCT CASE WHEN b.main_visited > 0 THEN b.user_id END) AS main_visited,
        COUNT(DISTINCT CASE WHEN b.mini_visited > 0 THEN b.user_id END) AS mini_visited
    FROM (select distinct cast(months as varchar) as months, user_id::varchar, new_ebu_base::varchar,
    CASE WHEN total_aum <= 1000 THEN '0-1K' 
         WHEN total_aum <= 10000 THEN '1K-10K'
         WHEN total_aum <= 100000 THEN '10K-1L'
         WHEN total_aum <= 500000 THEN '1L-5L' 
         ELSE '5L+' 
         END AS aum_range
    
    from  analytics_team.ebu_base_mom_v5_table) a
   left JOIN (
        SELECT 
            a.user_id,
            -- b.channel is removed from here
            TO_CHAR(DATE(created_at), 'yyyy-mm') AS months, 
            date(date_trunc('month',DATE(created_at))) AS visit_date,
            COUNT(DISTINCT created_at) AS visited_cnt,
            COUNT(DISTINCT CASE WHEN LOWER(platform) NOT LIKE '%paytm%' THEN created_at END) AS main_visited,
            COUNT(DISTINCT CASE WHEN LOWER(platform) LIKE '%paytm%' THEN created_at END) AS mini_visited
        FROM pf_analytics.user_activity_track a
        -- The JOIN to 'c' is removed from here
        WHERE DATE(created_at) >= '2025-04-01'
        GROUP BY a.user_id, months, visit_date -- c.channel is removed from GROUP BY
    ) b 
    ON a.user_id = b.user_id AND a.months = b.months
    -- *** ADD THE JOIN HERE, just like in the other CTEs ***
    LEFT JOIN analytics_team.user_level_channel_new_attribution c 
        ON a.user_id = c.user_id
    GROUP BY a.months, a.new_ebu_base,a.aum_range, b.visit_date, c.channel),

funds_metrics AS (
    SELECT 
        a.months,
        a.new_ebu_base,
        a.aum_range,
        c.channel,
        date(date_trunc('month',b.funds_date)) AS activity_date,
        COUNT(DISTINCT CASE WHEN b.funds_init > 0 THEN b.user_id END) AS funds_init,
        COUNT(DISTINCT CASE WHEN b.main_funds_init > 0 THEN b.user_id END) AS main_funds_init,
        COUNT(DISTINCT CASE WHEN b.mini_funds_init > 0 THEN b.user_id END) AS mini_funds_init,
        COUNT(DISTINCT CASE WHEN b.funds_added > 0 THEN b.user_id END) AS funds_added,
        COUNT(DISTINCT CASE WHEN b.main_funds_added > 0 THEN b.user_id END) AS main_funds_added,
        COUNT(DISTINCT CASE WHEN b.mini_funds_added > 0 THEN b.user_id END) AS mini_funds_added,
        
        SUM(b.funds_amount) AS funds_amount,
        SUM(b.main_funds_amount) AS main_funds_amount,
        SUM(b.mini_funds_amount) AS mini_funds_amount
    FROM (select distinct cast(months as varchar) as months, user_id::varchar, new_ebu_base::varchar ,
    CASE WHEN total_aum <= 1000 THEN '0-1K' 
         WHEN total_aum <= 10000 THEN '1K-10K'
         WHEN total_aum <= 100000 THEN '10K-1L' 
         WHEN total_aum <= 500000 THEN '1L-5L' 
         ELSE '5L+' 
         END AS aum_range
    
    from  analytics_team.ebu_base_mom_v5_table) a
 left  JOIN (
        SELECT 
            customer_id AS user_id,
            TO_CHAR(DATE(created_at), 'yyyy-mm') AS months,
            date(date_trunc('month',DATE(created_at))) AS funds_date,
            COUNT(DISTINCT id) AS funds_init,
            COUNT(DISTINCT CASE WHEN LOWER(platform) NOT LIKE '%paytm%' THEN id END) AS main_funds_init,
            COUNT(DISTINCT CASE WHEN LOWER(platform) LIKE '%paytm%' THEN id END) AS mini_funds_init,
            COUNT(DISTINCT CASE WHEN payment_status = 'S' THEN id END) AS funds_added,
            COUNT(DISTINCT CASE WHEN LOWER(platform) NOT LIKE '%paytm%' AND payment_status = 'S' THEN id END) AS main_funds_added,
            COUNT(DISTINCT CASE WHEN LOWER(platform) LIKE '%paytm%' AND payment_status = 'S' THEN id END) AS mini_funds_added,
            
            COALESCE(SUM(CASE WHEN payment_status = 'S' THEN amount END), 0) AS funds_amount,
            COALESCE(SUM(CASE WHEN LOWER(platform) NOT LIKE '%paytm%' AND payment_status = 'S' THEN amount ELSE 0 END), 0) AS main_funds_amount,
            COALESCE(SUM(CASE WHEN LOWER(platform) LIKE '%paytm%' AND payment_status = 'S' THEN amount ELSE 0 END), 0) AS mini_funds_amount
        FROM eq_fms.fms_txn
        WHERE fms_txn_type = 'C' AND DATE(created_at) >= '2025-04-01'
        GROUP BY customer_id, months, funds_date
    ) b 
    ON a.user_id = b.user_id AND a.months = b.months
    left join 
    analytics_team.user_level_channel_new_attribution c on a.user_id = c.user_id
    GROUP BY a.months, a.new_ebu_base,a.aum_range, b.funds_date, c.channel
)

-- Final Join
SELECT 
    COALESCE(o.months, v.months, f.months) AS months,
    COALESCE(o.new_ebu_base, v.new_ebu_base, f.new_ebu_base) AS new_ebu_base,
    COALESCE(o.aum_range, v.aum_range, f.aum_range) AS aum_range,
    COALESCE(o.activity_date, v.activity_date, f.activity_date) AS activity_date,
    coalesce(o.channel, v.channel, f.channel) as channel,
    o.base_count,

    -- User-level Order Metrics
    o.users_order_initiated,
    o.users_order_successful,
    o.users_order_main_init,
    o.users_order_mini_init,
    o.users_order_main_success,
    o.users_order_mini_success,

    -- Order Counts
    o.total_orders,
    o.total_success_orders,
    o.total_main_init,
    o.total_mini_init,
    o.total_main_success,
    o.total_mini_success,
    o.SIP_orders,
    o.success_SIP_orders,
    o.eq_orders,
    o.fo_orders,
    o.success_eq_orders,
    o.success_fo_orders,

    -- Brokerage metrics
    o.brokerage,
    o.main_brokerage,
    o.mini_brokerage,

    -- Visit Metrics
    v.visited_cnt,
    v.main_visited,
    v.mini_visited,

    -- Fund Metrics
    f.funds_init,
    f.main_funds_init,
    f.mini_funds_init,
    f.funds_added,
    f.main_funds_added,
    f.mini_funds_added,
    f.funds_amount,
    f.main_funds_amount,
    f.mini_funds_amount

FROM order_metrics o
FULL OUTER JOIN visit_metrics v 
  ON o.months = v.months AND o.new_ebu_base = v.new_ebu_base AND o.activity_date = v.activity_date
  AND o.channel = v.channel AND o.aum_range = v.aum_range 
FULL OUTER JOIN funds_metrics f 
  ON COALESCE(o.months, v.months) = f.months 
     AND COALESCE(o.new_ebu_base, v.new_ebu_base) = f.new_ebu_base 
     AND COALESCE(o.aum_range, v.aum_range) = f.aum_range
     AND COALESCE(o.activity_date, v.activity_date) = f.activity_date
     AND coalesce(o.channel, v.channel) = f.channel
where coalesce(o.channel, v.channel, f.channel) is not null
ORDER BY 1 DESC, 2 DESC, 3 DESC, 4 DESC;

-- AWS Redshift scheduled query
-- job_name: QS-analytics-prod-bi-user_level_data_khusi
-- console_url: https://ap-south-1.console.aws.amazon.com/redshiftv2/home?region=ap-south-1#/schedule-query-details?schedule=QS-analytics-prod-bi-user_level_data_khusi
-- fetched_at: 2026-06-30 04:28:30
--
truncate table analytics_team.user_level_data;
insert into analytics_team.user_level_data
(SELECT 
    a.user_id,
    DATE(opt_in_date) AS opt_in_date,
    DATE(ir_ready) AS ir_ready,
    DATE(funds_add_date) AS funds_add_date,
    f.total_funds_add,
    d.total_orders,
    main_last_visited_date,
    mini_last_visited_date,
    last_trade_date,
    eq_last_trade_date,
    fo_last_trade_date,
    onboarded_source,
    CASE 
        WHEN e.user_id IS NOT NULL THEN 'MF'
        ELSE 'EQ'
    END AS intent,
    fo_ir_ready,
    channel,
    enc_mobile,
    enc_first_name,
    enc_last_name

FROM (
    SELECT 
        user_id,
        opt_in_date,
        ir_ready,
        funds_add_date,
        onboarded_source 
    FROM analytics_team.user_wise_onboarding
    WHERE DATE(ir_ready) >= '2024-07-01'
) a

LEFT JOIN (
    SELECT 
        user_id,
        last_visited_date AS main_last_visited_date  
    FROM (
        SELECT 
            DISTINCT user_id,
            visited_date AS last_visited_date,
            platform, 
            ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY last_visited_date DESC) AS rnk
        FROM (
            SELECT 
                DISTINCT user_id,
                DATE(created_at) AS visited_date,
                platform 
            FROM pf_analytics.user_activity_track
            WHERE platform NOT IN ('paytm-ios','paytm-android')
            UNION ALL
            SELECT 
                DISTINCT user_id,
                DATE(created_at) AS visited_date,
                platform 
            FROM pf_analytics.user_activity_track_back_up
            WHERE platform NOT IN ('paytm-ios','paytm-android')
        )
    ) 
    WHERE rnk = 1
) b
ON a.user_id = b.user_id


LEFT JOIN (
    SELECT 
        user_id,
        last_visited_date AS mini_last_visited_date  
    FROM (
        SELECT 
            DISTINCT user_id,
            visited_date AS last_visited_date,
            platform, 
            ROW_NUMBER() OVER (PARTITION BY user_id ORDER BY last_visited_date DESC) AS rnk
        FROM (
            SELECT 
                DISTINCT user_id,
                DATE(created_at) AS visited_date,
                platform 
            FROM pf_analytics.user_activity_track
            WHERE platform IN ('paytm-ios','paytm-android')
            UNION ALL
            SELECT 
                DISTINCT user_id,
                DATE(created_at) AS visited_date,
                platform 
            FROM pf_analytics.user_activity_track_back_up
            WHERE platform IN ('paytm-ios','paytm-android')
        )
    ) 
    WHERE rnk = 1
) c
ON a.user_id = c.user_id


LEFT JOIN (select 
        client_id as user_id, 
        max(date(good_till_days_date)) as last_trade_date,
        max(case when segment = 'E' then date(good_till_days_date) end) as eq_last_trade_date,
        max(case when segment = 'D' then date(good_till_days_date) end) as fo_last_trade_date,
        count(distinct exch_order_no)as total_orders
    from eq_summary.order_summary
    where traded_qty > 0 
    group by client_id) d
ON a.user_id = d.user_id
LEFT JOIN (
    SELECT user_id 
    FROM mf_paytmmoney.user_onboarding_workflow_mapping 
    WHERE intent = 1
) e
ON a.user_id = e.user_id


LEFT JOIN 
(select   cast(customer_id as varchar) as user_id
       , sum(amount) AS total_funds_add
from     eq_fms.fms_txn
where    fms_txn_type = 'C'
and      payment_status = 'S'
group by customer_id ) f 
ON a.user_id = f.user_id


LEFT JOIN
(select         
user_id,
min(date(readiness_date)) as fo_ir_ready
from mf_paytmmoney.ir_users
where financial_product ='EQUITY'
and sub_product = 'FO'
group by 1) g
on a.user_id = g.user_id

LEFT JOIN
(
select distinct user_id::varchar as user_id, channel
from   analytics_team.user_level_channel_new_attribution
) h
on a.user_id = h.user_id

LEFT JOIN 

(select user_id, enc_mobile, enc_first_name, enc_last_name from mf_kyc.kyc_user_details) i
on a.user_id = i.user_id

order by a.opt_in_date desc)

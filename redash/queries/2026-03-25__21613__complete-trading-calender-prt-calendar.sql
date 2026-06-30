-- Redash query export
-- id: 21613
-- name: complete trading calender prt_calendar
-- created_at: 2026-03-25T08:06:41.556Z
-- updated_at: 2026-03-25T10:44:03.724Z
-- tags: (none)
-- categories: eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
CREATE   TABLE analytics_team.prt_calendar_trade_2030  AS


select calender_date, month ,day_of_week ,
case 
        -- historical: trust actual order data
WHEN a.calender_date < CURRENT_DATE AND b.order_date IS NOT NULL THEN 1
WHEN a.calender_date < CURRENT_DATE AND b.order_date IS NULL     THEN 0
        -- future: weekday + known holidays
WHEN a.calender_date >= CURRENT_DATE AND a.day_of_week IN (0, 6)  THEN 0
WHEN a.calender_date >= CURRENT_DATE AND a.calender_date IN (
            '2026-03-26', '2026-03-31', '2026-04-03',
            '2026-04-14', '2026-05-01', '2026-05-28',
            '2026-06-26', '2026-09-14', '2026-10-02',
            '2026-10-20', '2026-11-10', '2026-11-24',
            '2026-12-25'
) THEN 0
WHEN a.calender_date >= CURRENT_DATE THEN 1
ELSE 0
END AS is_trading_day

from  analytics_team.prt_calendar a

left join (  
select distinct date(good_till_days_date) as order_date from eq_summary.order_summary 
where traded_qty>0) b 
on a.calender_date = b.order_date

-- updated as new table name change --


--------- IF UPDATE EVER REQUIRED OR MISMATCH FOUND ---
-- update is_trading_day in calendar table based on confirmed data

-- UPDATE analytics_team.prt_calendar
-- SET is_trading_day = CASE
--         WHEN b.order_date IS NOT NULL THEN 1
--         ELSE 0
--       END
-- FROM analytics_team.prt_calendar a
-- LEFT JOIN (
--     SELECT DISTINCT DATE(good_till_days_date) AS order_date
--     FROM eq_summary.order_summary
--     WHERE traded_qty > 0
-- ) b ON a.calender_date = b.order_date
-- WHERE a.calender_date <= (SELECT MAX(trade_dt) FROM analytics_team.prt_trading_days_rnk);



---- if to add new holidays ----

-- UPDATE analytics_team.prt_calendar
-- SET is_trading_day = 0
-- WHERE calender_date IN (
--     '2027-01-26',
--     '2027-03-29',
--     '2027-04-14',
--     -- add all new 2027 holidays here
--     '2027-12-25'
-- );



----- TO EVER CHECK FOR A MISMATCH -----

-- SELECT
--       a.trade_dt
--     , a.mnth
--     , a.rnk
--     , b.trade_date
--     , b.mnth    AS future_mnth
--     , b.rnk     AS future_rnk
--     , CASE
--         WHEN b.trade_date IS NULL           THEN 'MISSING IN FUTURE TABLE'
--         WHEN a.mnth  != b.mnth              THEN 'MONTH MISMATCH'
--         WHEN a.rnk   != b.rnk               THEN 'RANK MISMATCH'
--         ELSE 'MISMATCH'
--       END AS issue
-- FROM analytics_team.prt_trading_days_rnk a
-- LEFT JOIN analytics_team.prt_future_trading_days_rnk b
--     ON a.trade_dt = b.trade_date
-- WHERE a.trade_dt >= (SELECT MIN(trade_date) FROM analytics_team.prt_future_trading_days_rnk)
--   AND a.trade_dt <= (SELECT MAX(trade_dt)   FROM analytics_team.prt_trading_days_rnk)
--   AND NOT (
--         a.trade_dt = b.trade_date
--     AND a.mnth     = b.mnth
--     AND a.rnk      = b.rnk
--   )
-- ORDER BY a.trade_dt;

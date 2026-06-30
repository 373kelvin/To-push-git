-- Redash query export
-- id: 22080
-- name: EQ AUM Pledged/Unpledged Traded in Last 30 Days
-- created_at: 2026-04-20T14:56:25.941Z
-- updated_at: 2026-04-20T16:39:28.168Z
-- tags: (none)
-- categories: mf, eq_trading
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT 
a.aum_frequency,
COUNT(DISTINCT a.user_id) AS base_users,
COUNT(DISTINCT t.user_id) AS traded_last_30d,
COUNT(DISTINCT p.user_id) AS pledged_users,
COUNT(DISTINCT CASE WHEN t.user_id IS NOT NULL AND p.user_id IS NOT NULL THEN a.user_id END) AS pledged_traded_last_30d

FROM (Select user_id,
CASE 
WHEN total_aum > 50 AND total_aum < 100000 THEN 'a. less than 1L'
WHEN total_aum >= 100001 AND total_aum <= 2500000 THEN 'b. between 1L-25L'
WHEN total_aum >= 2500001 AND total_aum <= 5000000 THEN 'c. between 25L-50L'
WHEN total_aum >= 5000001 AND total_aum <= 10000000 THEN 'd. between 50L-1Cr'
WHEN total_aum > 10000000 THEN 'e. more than 1Cr'
ELSE 'f. NA'
END AS aum_frequency
FROM analytics_team.rms_client_security_limit_2
) a

LEFT JOIN (
SELECT DISTINCT client_id AS user_id
FROM eq_summary.order_summary
WHERE traded_qty > 0
AND good_till_days_date::date >= current_date - interval '30' day)t 
ON a.user_id = t.user_id

LEFT JOIN (
SELECT DISTINCT client_id AS user_id
FROM eq_fo_margin_pledge.pledge_request
WHERE internal_status = 7) p
ON a.user_id = p.user_id

WHERE a.aum_frequency <> 'f. NA'

GROUP BY 1
ORDER BY 1;

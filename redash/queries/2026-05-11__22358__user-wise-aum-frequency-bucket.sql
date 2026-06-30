-- Redash query export
-- id: 22358
-- name: User wise AUM & Frequency bucket
-- created_at: 2026-05-11T08:04:19.927Z
-- updated_at: 2026-05-11T08:04:19.927Z
-- tags: (none)
-- categories: mf
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT 
user_id,aum_frequency,total_aum
FROM (
SELECT user_id,total_aum,
CASE 
    WHEN total_aum > 50 AND total_aum < 100000 THEN 'a. less than 1L'
    WHEN total_aum >= 100001 AND total_aum <= 2500000 THEN 'b. between 1L-25L'
    WHEN total_aum >= 2500001 AND total_aum <= 5000000 THEN 'c. between 25L-50L'
    WHEN total_aum >= 5000001 AND total_aum <= 10000000 THEN 'd. between 50L-1Cr'
    WHEN total_aum > 10000000 THEN 'e. more than 1Cr'
    ELSE 'f. NA'
    END AS aum_frequency
FROM analytics_team.rms_client_security_limit_2 ) a

WHERE a.aum_frequency <> 'f. NA'
and user_id is not null 
ORDER BY a.user_id;

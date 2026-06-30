-- Redash query export
-- id: 22618
-- name: TNC Accept date range
-- created_at: 2026-05-20T10:05:36.665Z
-- updated_at: 2026-05-20T10:12:04.979Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 18
-- parameters: start_date, end_date
SELECT DISTINCT user_id AS users, DATE(created_at) as created_date
FROM mf_paytmmoney.user_tnc_accept
WHERE tnc_id = 33
  AND DATE(created_at) BETWEEN '{{start_date}}' AND '{{end_date}}'
  AND id >= 198180000
  
  
  
  
  -- ═══════════════════════════════════════════════════════════════
-- id FILTER REFERENCE — mf_paytmmoney.user_tnc_accept
-- Use id BETWEEN to hit PRIMARY KEY index (no index on created_at)
-- ═══════════════════════════════════════════════════════════════
--
-- MONTH        START id        END id
-- Jan 2026     198,180,000     202,499,999
-- Feb 2026     202,500,000     206,849,999
-- Mar 2026     206,850,000     211,692,999
-- Apr 2026     211,693,000     218,269,999
-- May 2026     218,270,000     222,905,074   (till May 20)
--
-- FROM Jan 2026 till today:   id >= 198180000
-- FROM Feb 2026 till today:   id >= 202500000
-- FROM Apr 2026 till today:   id >= 211693000
--
-- EXAMPLE — single month:
--   AND id BETWEEN 211693000 AND 218269999   -- Apr 2026
--   AND DATE(created_at) BETWEEN '2026-04-01' AND '2026-04-30'
-- ═══════════════════════════════════════════════════════════════

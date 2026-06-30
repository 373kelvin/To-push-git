-- Redash query export
-- id: 22234
-- name: watchlist related
-- created_at: 2026-05-04T06:04:32.934Z
-- updated_at: 2026-05-04T06:04:32.934Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
--select * from watchlist.user_watchlist limit 1000


select *
from bodatadb.equity_scrip_master
where id in (
1000004416,
1000008378,
1000001121,
1000004116,
1000002872,
1000000159,
1000007713,
1000006939
);

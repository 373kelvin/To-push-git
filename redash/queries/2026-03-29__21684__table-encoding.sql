-- Redash query export
-- id: 21684
-- name: table encoding
-- created_at: 2026-03-29T12:00:08.913Z
-- updated_at: 2026-03-29T12:00:08.913Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
SELECT *
FROM pg_table_def 
WHERE tablename  IN (
    'pml_aop_fy_2026_27',
    'prt_temp_final_aop_2025_2027_v2'
)
AND schemaname = 'analytics_team'
ORDER BY 1, sortkey


drop table analytics_team.prt_temp_final_aop_2025_2027_v2

prt_temp_final_aop_2025_2027_v2


CREATE TABLE analytics_team.prt_temp_final_aop_2025_2027_v2
(
    channel VARCHAR(100) ENCODE lzo,
    metric  VARCHAR(100) ENCODE lzo,
    month   DATE ENCODE raw,
    aop     NUMERIC(18,4) ENCODE az64
)
DISTSTYLE AUTO
SORTKEY (month);

-- Step 2: Insert data
INSERT INTO analytics_team.prt_temp_final_aop_2025_2027_v2 (
    channel,
    metric,
    month,
    aop
)
SELECT 
    channel,
    metric,
    month,
    aop
FROM analytics_team.prt_temp_final_aop_2025_2027;

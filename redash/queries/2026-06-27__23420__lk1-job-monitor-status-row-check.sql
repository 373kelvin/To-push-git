-- Redash query export
-- id: 23420
-- name: LK1 Job Monitor — Status & Row Check
-- created_at: 2026-06-27T22:48:36.824Z
-- updated_at: 2026-06-27T23:34:43.816Z
-- tags: monitoring, lk1, pratham
-- categories: lk1_ob_data_prep, monitoring
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- description: Monitors sp_refresh_lk1 job log — shows last 5 runs with status, row counts, duration and errors. Also checks current row count and data freshness of ob_data_prep_temp_with_workflow_lk1.
-- Latest lk1_refresh run (for watchdog monitor)
SELECT
    run_id,
    job_name,
    status,
    triggered_by,
    started_at,
    ended_at,
    DATEDIFF(minute, started_at, GETDATE()) AS minutes_running_utc,
    duration_secs,
    rows_before,
    rows_after,
    rows_diff,
    error_msg
FROM analytics_team.prt_lk1_job_log
WHERE job_name = 'lk1_refresh'
ORDER BY run_id DESC
LIMIT 1;

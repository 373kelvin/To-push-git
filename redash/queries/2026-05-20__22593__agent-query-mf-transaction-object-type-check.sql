-- Redash query export
-- id: 22593
-- name: AGENT QUERY: mf_transaction object type check
-- created_at: 2026-05-20T05:28:14.572Z
-- updated_at: 2026-05-20T05:28:14.572Z
-- tags: agent-query, schema-validation
-- categories: uncategorized
-- is_draft: True
-- is_archived: False
-- data_source_id: 45
-- description: Agent validation — checks whether mf_transaction.mf_transaction is a TABLE or VIEW in Redshift, and lists all column names and data types.
SELECT
    t.table_schema,
    t.table_name,
    t.table_type,
    c.column_name,
    c.ordinal_position,
    c.data_type,
    c.character_maximum_length,
    c.is_nullable
FROM information_schema.tables t
JOIN information_schema.columns c
    ON  c.table_schema = t.table_schema
    AND c.table_name   = t.table_name
WHERE t.table_schema = 'mf_transaction'
  AND t.table_name   = 'mf_transaction'
ORDER BY c.ordinal_position

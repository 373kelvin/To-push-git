-- Redash query export
-- id: 22448
-- name: routme mobile internal
-- created_at: 2026-05-13T12:32:54.415Z
-- updated_at: 2026-06-12T10:19:27.552Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
-- parameters: s3_uri
--drop table if exists analytics_team.sms_recon_data_routemobile_bct;
--create table analytics_team.sms_recon_data_routemobile_bct as
-- select messageid, dlr_status, month, submit_date, msgparts
-- from analytics_team.sms_recon_data_routemobile limit 0;

copy analytics_team.sms_recon_data_routemobile_prt
(messageid, msgparts, dlr_status, submit_date, month)
from '{{ s3_uri }}'
iam_role 'arn:aws:iam::656952484900:role/S3toRedshiftLoad'
delimiter ','
IGNOREHEADER 1;

update analytics_team.sms_recon_data_routemobile_prt 
set month = to_char(submit_date::date, 'yyyy-mm');

select * from analytics_team.sms_recon_data_routemobile_bct limit 500;

-- Redash query export
-- id: 22839
-- name: deva internal
-- created_at: 2026-06-01T15:22:43.728Z
-- updated_at: 2026-06-12T10:56:19.281Z
-- tags: (none)
-- categories: uncategorized
-- is_draft: False
-- is_archived: False
-- data_source_id: 45
SELECT
    SUM(sent_units) AS total_sent_units,
    SUM(delivered_units) AS total_delivered_units
FROM

(select 
    case
        when message_length between 1 and 160 then 1
        when message_length between 161 and 320 then 2
        when message_length between 321 and 480 then 3
        else 0
    end as message_parts,

 count(*) * 
    case
        when message_length between 1 and 160 then 1
        when message_length between 161 and 320 then 2
        when message_length between 321 and 480 then 3
        else 0
    end as sent_units,
    
    count(case when b.msg_uuid is not null  then 1 end) *
    case
        when message_length between 1 and 160 then 1
        when message_length between 161 and 320 then 2
        when message_length between 321 and 480 then 3
        else 0
    end as delivered_units  from 

(select msg_uuid ,message_length 
from analytics_team.sms_recon_data_internal
where status = 'SENT'
and delivery_provider = 'AIRTEL'

and created_at between '2026-03-01 00:00:00' and '2026-03-31 23:59:59'
) a
left join 
(select msg_uuid 
from analytics_team.sms_recon_data_internal
where status = 'DELIVERED'
and delivery_provider = 'AIRTEL'
and created_at between '2026-03-01 00:00:00' and '2026-03-31 23:59:59'
) b
on a.msg_uuid = b.msg_uuid
group by  message_parts)

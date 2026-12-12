begin;

-- Older notifications have no comment ID. The insert trigger and the comment
-- use the same transaction timestamp. Leave ambiguous or missing matches alone.
with candidates as (
  select n.id as notification_id, c.body,
         count(*) over (partition by n.id) as match_count
  from public.app_notifications n
  join public.report_comments c
    on c.report_id = n.report_id
   and c.created_at = n.created_at
   and c.author_id <> n.recipient_id
  where n.notification_type = 'new_comment'
    and nullif(btrim(n.data ->> 'comment_body'), '') is null
)
update public.app_notifications n
set data = n.data || jsonb_build_object('comment_body', c.body)
from candidates c
where n.id = c.notification_id and c.match_count = 1;

commit;

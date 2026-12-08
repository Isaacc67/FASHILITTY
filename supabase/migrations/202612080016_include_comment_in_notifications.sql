-- Store the submitted comment in new-comment notification payloads so the
-- recipient can read it directly from the inbox detail view.
create or replace function public.notify_report_comment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  target_report public.reports%rowtype;
  author_name text;
  payload jsonb;
  admin_profile record;
begin
  select * into target_report from public.reports where id = new.report_id;
  select full_name into author_name
  from public.profiles where id = new.author_id;
  payload := jsonb_build_object(
    'report_number', 'TC-' || target_report.report_number,
    'report_title', target_report.title,
    'status', target_report.status,
    'actor_name', coalesce(author_name, 'FASHILITTY user'),
    'comment_body', new.body
  );

  if target_report.reporter_id is distinct from new.author_id then
    insert into public.app_notifications (
      recipient_id, report_id, notification_type, data
    ) values (
      target_report.reporter_id, new.report_id, 'new_comment', payload
    );
  end if;

  for admin_profile in
    select id from public.profiles where role = 'administrator'
  loop
    if admin_profile.id is distinct from new.author_id then
      insert into public.app_notifications (
        recipient_id, report_id, notification_type, data
      ) values (
        admin_profile.id, new.report_id, 'new_comment', payload
      );
    end if;
  end loop;
  return new;
end;
$$;

create table if not exists public.app_notifications (
  id bigint generated always as identity primary key,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  report_id uuid references public.reports(id) on delete cascade,
  notification_type text not null check (
    notification_type in (
      'new_report', 'report_updated', 'report_assigned',
      'assignment_removed', 'new_comment', 'report_escalated',
      'technician_update'
    )
  ),
  data jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create index if not exists app_notifications_recipient_created_idx
on public.app_notifications (recipient_id, created_at desc);

create index if not exists app_notifications_unread_idx
on public.app_notifications (recipient_id, read_at)
where read_at is null;

alter table public.app_notifications enable row level security;
grant select on public.app_notifications to authenticated;
revoke update on public.app_notifications from authenticated;

drop policy if exists "users read their own notifications"
on public.app_notifications;
create policy "users read their own notifications"
on public.app_notifications for select to authenticated
using (recipient_id = (select auth.uid()));

create or replace function public.mark_notification_read(
  target_notification_id bigint
)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.app_notifications
  set read_at = coalesce(read_at, now())
  where id = target_notification_id
    and recipient_id = (select auth.uid());
$$;

create or replace function public.mark_all_notifications_read()
returns void
language sql
security definer
set search_path = ''
as $$
  update public.app_notifications
  set read_at = now()
  where recipient_id = (select auth.uid())
    and read_at is null;
$$;

revoke all on function public.mark_notification_read(bigint)
from public, anon;
grant execute on function public.mark_notification_read(bigint)
to authenticated;

revoke all on function public.mark_all_notifications_read()
from public, anon;
grant execute on function public.mark_all_notifications_read()
to authenticated;

create or replace function public.notify_report_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor_id uuid := (select auth.uid());
  actor_name text;
  payload jsonb;
  admin_profile record;
begin
  select full_name into actor_name
  from public.profiles
  where id = actor_id;

  payload := jsonb_build_object(
    'report_number', 'TC-' || new.report_number,
    'report_title', new.title,
    'status', new.status,
    'actor_name', coalesce(actor_name, 'FASHILITTY')
  );

  if tg_op = 'INSERT' then
    for admin_profile in
      select id from public.profiles where role = 'administrator'
    loop
      if admin_profile.id is distinct from actor_id then
        insert into public.app_notifications (
          recipient_id, report_id, notification_type, data
        ) values (
          admin_profile.id, new.id, 'new_report', payload
        );
      end if;
    end loop;
    return new;
  end if;

  if new.assigned_technician_id is distinct from old.assigned_technician_id then
    if new.assigned_technician_id is not null and
       new.assigned_technician_id is distinct from actor_id then
      insert into public.app_notifications (
        recipient_id, report_id, notification_type, data
      ) values (
        new.assigned_technician_id, new.id, 'report_assigned', payload
      );
    end if;

    if old.assigned_technician_id is not null and
       old.assigned_technician_id is distinct from actor_id then
      insert into public.app_notifications (
        recipient_id, report_id, notification_type, data
      ) values (
        old.assigned_technician_id, new.id, 'assignment_removed', payload
      );
    end if;
  end if;

  if new.reporter_id is distinct from actor_id and (
    new.status is distinct from old.status or
    new.priority is distinct from old.priority or
    new.assigned_technician_id is distinct from old.assigned_technician_id or
    new.due_at is distinct from old.due_at or
    new.is_escalated is distinct from old.is_escalated
  ) then
    insert into public.app_notifications (
      recipient_id, report_id, notification_type, data
    ) values (
      new.reporter_id,
      new.id,
      case
        when new.is_escalated and not old.is_escalated
          then 'report_escalated'
        when public.current_app_role() = 'technician'
          then 'technician_update'
        else 'report_updated'
      end,
      payload
    );
  end if;

  if public.current_app_role() = 'technician' then
    for admin_profile in
      select id from public.profiles where role = 'administrator'
    loop
      if admin_profile.id is distinct from actor_id then
        insert into public.app_notifications (
          recipient_id, report_id, notification_type, data
        ) values (
          admin_profile.id, new.id, 'technician_update', payload
        );
      end if;
    end loop;
  elsif new.is_escalated and not old.is_escalated then
    for admin_profile in
      select id from public.profiles where role = 'administrator'
    loop
      if admin_profile.id is distinct from actor_id then
        insert into public.app_notifications (
          recipient_id, report_id, notification_type, data
        ) values (
          admin_profile.id, new.id, 'report_escalated', payload
        );
      end if;
    end loop;
  end if;

  return new;
end;
$$;

drop trigger if exists notify_report_change_after_write on public.reports;
create trigger notify_report_change_after_write
after insert or update on public.reports
for each row execute procedure public.notify_report_change();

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
  select * into target_report
  from public.reports
  where id = new.report_id;

  select full_name into author_name
  from public.profiles
  where id = new.author_id;

  payload := jsonb_build_object(
    'report_number', 'TC-' || target_report.report_number,
    'report_title', target_report.title,
    'status', target_report.status,
    'actor_name', coalesce(author_name, 'FASHILITTY user')
  );

  if target_report.reporter_id is distinct from new.author_id then
    insert into public.app_notifications (
      recipient_id, report_id, notification_type, data
    ) values (
      target_report.reporter_id, new.report_id, 'new_comment', payload
    );
  end if;

  if target_report.assigned_technician_id is not null and
     target_report.assigned_technician_id is distinct from new.author_id then
    insert into public.app_notifications (
      recipient_id, report_id, notification_type, data
    ) values (
      target_report.assigned_technician_id,
      new.report_id,
      'new_comment',
      payload
    );
  end if;

  for admin_profile in
    select id from public.profiles where role = 'administrator'
  loop
    if admin_profile.id is distinct from new.author_id and
       admin_profile.id is distinct from target_report.reporter_id and
       admin_profile.id is distinct from target_report.assigned_technician_id
    then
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

drop trigger if exists notify_report_comment_after_insert
on public.report_comments;
create trigger notify_report_comment_after_insert
after insert on public.report_comments
for each row execute procedure public.notify_report_comment();

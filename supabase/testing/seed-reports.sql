-- Run after create-users.mjs and migrations 001–023 in the Supabase SQL Editor.
begin;

-- Set true to restore only the deleted leaderboard account's report history.
create temporary table qa_seed_options on commit drop as select false as collector_only;

create temporary table qa_accounts on commit drop as
select case when u.email = 'creamy@example.com' then 'collector'
  else split_part(split_part(u.email, '@', 1), '.', 3) end as handle, p.id, u.email
from auth.users u
join public.profiles p on p.id = u.id
where u.raw_app_meta_data ->> 'fashilitty_qa' = 'submission-v1'
  and u.email in (
    'fashilitty.qa.admin@example.com', 'fashilitty.qa.fresh@example.com',
    'fashilitty.qa.active@example.com', 'fashilitty.qa.collector@example.com',
    'fashilitty.qa.suspended@example.com', 'fashilitty.qa.appeals@example.com', 'creamy@example.com'
  )
union
select 'collector', p.id, u.email
from auth.users u join public.profiles p on p.id = u.id
where (select collector_only from qa_seed_options)
  and u.email = 'creamy@example.com'
  and p.institutional_id = '9900004' and p.role = 'reporter';

create temporary table qa_report_cases (
  case_id text primary key,
  reporter text not null,
  title text not null,
  location text not null,
  category text not null,
  target_status text not null,
  priority public.report_priority not null,
  technician text,
  due_days integer,
  escalated boolean not null default false,
  history_months integer not null default 0,
  history_days integer not null default 0,
  report_id uuid
) on commit drop;

insert into qa_report_cases (
  case_id, reporter, title, location, category, target_status, priority, technician, due_days, escalated
) values
  ('A01', 'active', 'Ceiling light flickers during class', 'Block H · Room H101', 'Electrical', 'submitted', 'unassessed', null, null, false),
  ('A02', 'active', 'Water drips under the washbasin', 'Block D · Room D202', 'Plumbing', 'under_review', 'medium', null, 3, false),
  ('A03', 'active', 'Projector loses signal during lessons', 'DK1', 'Equipment', 'in_progress', 'high', 'QATECH01', -2, true),
  ('A04', 'active', 'Study chair has a loose leg', 'Library', 'Furniture', 'resolved', 'medium', 'QATECH02', -4, false),
  ('A05', 'active', 'Duplicate report about a blocked sink', 'Cafeteria', 'Plumbing', 'rejected', 'low', null, null, false),
  ('A06', 'active', 'Door closer still slams after repair', 'Block M · Room M206', 'Equipment', 'under_review', 'high', 'QATECH02', 5, false),
  ('A07', 'active', 'Reading lamp above desk does not switch on', 'Library', 'Electrical', 'in_progress', 'low', 'QATECH01', 2, false),
  ('A08', 'active', 'Bench seat panel has pulled away', 'Badminton Hall', 'Furniture', 'under_review', 'medium', null, -1, true),
  ('A09', 'active', 'Water dispenser has stopped cooling', 'Gym', 'Equipment', 'submitted', 'unassessed', null, null, false),
  ('A10', 'active', 'Desk socket cover is cracked', 'DK2', 'Electrical', 'under_review', 'high', 'QATECH01', 1, false),
  ('A11', 'active', 'Tap handle sticks when turned off', 'Swimming Pool', 'Plumbing', 'resolved', 'low', 'QATECH02', 0, false),
  ('A12', 'active', 'Whiteboard tray is missing a bracket', 'Block C · Room C203', 'Furniture', 'submitted', 'unassessed', null, null, false),
  ('S01', 'suspended', 'Hand dryer stops after a few seconds', 'Library', 'Equipment', 'submitted', 'unassessed', null, null, false),
  ('S02', 'suspended', 'Table rocks when someone leans on it', 'Block K · Room K106', 'Furniture', 'submitted', 'unassessed', null, null, false),
  ('S03', 'suspended', 'Ceiling light above the rear row is out', 'DK3', 'Electrical', 'submitted', 'unassessed', null, null, false),
  ('R01', 'appeals', 'Water pooling near the washbasin', 'Block D · Room D303E', 'Plumbing', 'under_review', 'medium', null, null, false),
  ('R02', 'appeals', 'Classroom is missing its HDMI adapter', 'DK4', 'Equipment', 'submitted', 'unassessed', null, null, false),
  ('R03', 'appeals', 'Exposed wire under a study desk', 'Block M · Room M104', 'Electrical', 'submitted', 'unassessed', null, null, false);

-- Additional resolved cases exercise multiple pages, each frame tier, and the
-- achievements and leaderboard across distinct categories, areas and months.
with issues as (
  select * from (values
    (0, 'Loose power outlet', 'Electrical'),
    (1, 'Persistent tap drip', 'Plumbing'),
    (2, 'Loose desk support', 'Furniture'),
    (3, 'Sticking door closer', 'Equipment'),
    (4, 'Dim reading light', 'Electrical'),
    (5, 'Slow floor drain', 'Plumbing'),
    (6, 'Broken chair backrest', 'Furniture'),
    (7, 'Noisy ventilation grille', 'Equipment'),
    (8, 'Broken light switch cover', 'Electrical'),
    (9, 'Low water pressure', 'Plumbing')
  ) as defects(issue_index, title, category)
)
insert into qa_report_cases (
  case_id, reporter, title, location, category, target_status, priority,
  technician, due_days, history_months, history_days
)
select 'C' || lpad(n::text, 2, '0'), 'collector', issues.title,
  case
    when n between 41 and 44 then 'DK' || (n - 36)
    else format('Block %s · Room %s%s',
      blocks[1 + (n - 1) / 10], blocks[1 + (n - 1) / 10],
      case when (n - 1) % 10 < 6 then 101 + (n - 1) % 10
        else 195 + (n - 1) % 10 end)
  end,
  issues.category, 'resolved', (array['low', 'medium', 'high']::public.report_priority[])[1 + n % 3],
  case when issues.category = 'Electrical' then 'QATECH01' else 'QATECH02' end,
  null, case when n <= 2 then 2 when n <= 4 then 1 else 0 end,
  case when n between 5 and 42 then 1 + (n - 5) / 4 else 0 end
from generate_series(1, 46) as batch(n)
cross join (select array['H', 'D', 'K', 'M', 'C'] as blocks) campus
join issues on issues.issue_index = (n - 1) % 10;

do $$
declare
  entry qa_report_cases%rowtype;
  moderation record;
  admin_id uuid;
  reporter_id uuid;
  technician_id uuid;
  saved_report_id uuid;
  event_time timestamptz;
  deadline timestamptz;
  oldest_notification bigint;
  collector_only boolean := (select o.collector_only from qa_seed_options o);
  collector_id uuid;
  collector_points integer;
  monthly_points integer;
begin
  if (select count(*) from qa_accounts where handle = 'collector') <> 1 then
    raise exception 'Create the replacement collector account before running this script.';
  end if;
  if not collector_only and (select count(*) from qa_accounts) <> 6 then
    raise exception 'Create the six marked QA accounts before running this script.';
  end if;

  select id into strict collector_id from qa_accounts where handle = 'collector';
  perform pg_advisory_xact_lock(hashtextextended(collector_id::text, 19));

  if exists (select 1 from public.reports r join qa_accounts a on a.id = r.reporter_id
             where a.handle = 'collector' or (not collector_only and a.handle in ('active', 'suspended', 'appeals'))) then
    raise exception 'Seed reports already exist. Check the existing reports before reseeding.';
  end if;

  if collector_only then
    if not exists (
      select 1 from qa_accounts a join public.profiles p on p.id = a.id
      where a.id = collector_id and a.email = 'creamy@example.com'
        and p.institutional_id = '9900004' and p.role = 'reporter'
    ) then
      raise exception 'The restore requires reporter 9900004 with email creamy@example.com.';
    end if;
    delete from qa_report_cases where reporter <> 'collector';
    select p.id into admin_id
    from public.profiles p left join qa_accounts a on a.id = p.id
    where p.role = 'administrator'
    order by (a.handle is not distinct from 'admin') desc, p.id
    limit 1;
    if admin_id is null then raise exception 'An existing administrator is required to restore report history.'; end if;
    if not exists (select 1 from public.technicians where active and is_available) then
      raise exception 'At least one active, available technician is required to restore resolved reports.';
    end if;
    -- Reconcile any previous manual balance so the report triggers earn the
    -- points from the ledger without adding them to a manual 3,000-point grant.
    update public.reward_profiles r
    set total_points = (select coalesce(sum(points), 0) from public.point_transactions p where p.user_id = collector_id)
    where r.user_id = collector_id;
  else
    select id into strict admin_id from qa_accounts where handle = 'admin';
    update public.profiles set role = 'administrator', account_type = 'staff', institutional_id = 'QAADMIN1'
    where id = admin_id;

    if exists (
      select 1 from public.technicians
      where staff_id in ('QATECH01', 'QATECH02', 'QATECH03', 'QATECH04')
        and id::text not in ('6d6c1f31-dc0d-45cb-950c-000000000001', '6d6c1f31-dc0d-45cb-950c-000000000002',
          '6d6c1f31-dc0d-45cb-950c-000000000003', '6d6c1f31-dc0d-45cb-950c-000000000004')
    ) then raise exception 'A QA staff ID belongs to an existing technician.';
    end if;

    insert into public.technicians (id, staff_id, full_name, specialty, is_available, active) values
      ('6d6c1f31-dc0d-45cb-950c-000000000001', 'QATECH01', 'MOHD ARIF HASSAN', 'Electrical', true, true),
      ('6d6c1f31-dc0d-45cb-950c-000000000002', 'QATECH02', 'CHONG MEI LING', 'General', true, true),
      ('6d6c1f31-dc0d-45cb-950c-000000000003', 'QATECH03', 'RAJESH KUMAR', 'Plumbing', false, true),
      ('6d6c1f31-dc0d-45cb-950c-000000000004', 'QATECH04', 'NURUL LINDA ISMAIL', 'Equipment', false, false)
    on conflict (id) do update set full_name = excluded.full_name, staff_id = excluded.staff_id,
      specialty = excluded.specialty, is_available = excluded.is_available, active = excluded.active;
  end if;

  -- Load bulk history first so the active reports appear at the top for the admin.
  for entry in select * from qa_report_cases order by (reporter <> 'collector'), case_id loop
    select id into strict reporter_id from qa_accounts where handle = entry.reporter;
    select id into technician_id from public.technicians
    where entry.technician is not null and (
      staff_id = entry.technician or (collector_only and active and is_available)
    ) and (not collector_only or (active and is_available))
    order by (staff_id = entry.technician) desc, id limit 1;
    event_time := case when entry.history_months = 0 then now() - make_interval(days => entry.history_days)
      else date_trunc('month', now()) - make_interval(months => entry.history_months) + interval '2 days' end;
    deadline := now() + make_interval(days => entry.due_days);

    perform set_config('request.jwt.claim.sub', reporter_id::text, true);
    insert into public.reports (reporter_id, title, location, category, description, created_at)
    values (reporter_id, entry.title,
      entry.location, entry.category,
      case entry.case_id
        when 'A01' then 'The light above the whiteboard flickers every few seconds.'
        when 'A03' then 'The screen goes black five to ten minutes after a laptop is connected by HDMI. We tried a second cable and it still happened.'
        when 'A06' then 'The door started slamming again the day after the closer was adjusted. It is loud enough to interrupt the class next door.'
        when 'A09' then 'The chilled tap has been dispensing room-temperature water all morning.'
        else entry.title || '. I first noticed it earlier this week at ' || entry.location || '. It was still happening when I checked again today.' end,
      event_time)
    returning id into saved_report_id;

    update qa_report_cases set report_id = saved_report_id where case_id = entry.case_id;

    perform set_config('request.jwt.claim.sub', admin_id::text, true);
    if entry.target_status in ('in_progress', 'resolved') or entry.case_id = 'A06' then
      perform public.admin_manage_report(saved_report_id, 'under_review', entry.priority,
        technician_id, entry.category, entry.location, deadline, false, null);
    end if;
    if entry.target_status = 'resolved' or entry.case_id = 'A06' then
      perform public.admin_manage_report(saved_report_id, 'in_progress', entry.priority,
        technician_id, entry.category, entry.location, deadline, false, null);
    end if;
    if entry.case_id = 'A06' then
      perform public.admin_manage_report(saved_report_id, 'resolved', entry.priority,
        technician_id, entry.category, entry.location, deadline, false, 'Technician adjusted the door closer.');
    end if;
    if entry.target_status <> 'submitted' then
      perform public.admin_manage_report(saved_report_id, entry.target_status, entry.priority,
        technician_id, entry.category, entry.location, deadline, entry.escalated,
        case entry.case_id
          when 'A03' then 'Escalated because the projector is needed for classes.'
          when 'A05' then 'Closed as a duplicate without a strike.'
          when 'A06' then 'Reopened after the reporter confirmed the problem returned.'
          else null end);
    end if;

    if entry.case_id in ('A03', 'A06') then
      insert into public.report_comments (report_id, author_id, body)
      values (saved_report_id, admin_id, 'Thanks for reporting this. Can you confirm when it occurs?');
    end if;
    if entry.case_id in ('A03', 'A06', 'C01', 'C02', 'C03', 'C04', 'C05') then
      perform set_config('request.jwt.claim.sub', reporter_id::text, true);
      insert into public.report_comments (report_id, author_id, body)
      values (saved_report_id, reporter_id, case entry.case_id
        when 'A03' then 'It happened again during the 10 am class, about five minutes after we connected the laptop.'
        when 'A06' then 'It still slams when the door is released from halfway open. I noticed it again after the afternoon class.'
        else 'I checked the same spot again after class and could still reproduce the problem.' end);
    end if;
    if entry.history_months > 0 or entry.history_days > 0 then
      update public.point_transactions set created_at = event_time where report_id = saved_report_id;
    end if;
  end loop;

  for moderation in
    select case_id, report_id, reporter, location from qa_report_cases
    where reporter in ('suspended', 'appeals') order by case_id
  loop
    perform set_config('request.jwt.claim.sub', admin_id::text, true);
    perform public.admin_moderate_report(moderation.report_id, 'issue', 'Facilities checked the location and could not confirm the reported fault.');
    if moderation.reporter = 'appeals' then
      select id into strict reporter_id from qa_accounts where handle = 'appeals';
      perform set_config('request.jwt.claim.sub', reporter_id::text, true);
      perform public.request_strike_review(moderation.report_id, 'Please review the location and original report again.');
      perform set_config('request.jwt.claim.sub', admin_id::text, true);
      if moderation.case_id = 'R02' then
        perform public.admin_moderate_report(moderation.report_id, 'uphold', 'The review did not confirm the reported issue.');
      elsif moderation.case_id = 'R03' then
        perform public.admin_moderate_report(moderation.report_id, 'overturn', 'The maintenance team confirmed the issue.');
        perform public.admin_manage_report(moderation.report_id, 'under_review', 'high', null,
          'Electrical', moderation.location, null, false, 'Reopened after the strike was overturned.');
      end if;
    end if;
  end loop;

  select id into strict reporter_id from qa_accounts where handle = 'collector';
  perform set_config('request.jwt.claim.sub', reporter_id::text, true);
  perform public.refresh_reward_achievements(reporter_id);
  perform public.equip_reward_frame('hero');

  if collector_only then
    select coalesce(sum(points), 0),
      coalesce(sum(points) filter (where created_at >= date_trunc('month', now())), 0)
    into collector_points, monthly_points
    from public.point_transactions where user_id = collector_id;
    raise notice 'Reporter 9900004 has % lifetime and % monthly points from report transactions.',
      collector_points, monthly_points;
  end if;

  for reporter_id in select id from qa_accounts where not collector_only or handle = 'collector' loop
    perform set_config('request.jwt.claim.sub', reporter_id::text, true);
    select min(id) into oldest_notification from public.app_notifications where recipient_id = reporter_id;
    if oldest_notification is not null then
      perform public.mark_notification_read(oldest_notification);
    end if;
  end loop;
end;
$$;

select q.case_id, public.format_report_reference(r.report_number) as report_number,
  r.title, r.status, r.priority
from qa_report_cases q join public.reports r on r.id = q.report_id
order by q.case_id;

commit;

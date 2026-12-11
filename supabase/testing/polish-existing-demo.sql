-- Update the display data from the original seed. This script is safe to rerun.
begin;

create temporary table demo_names on commit drop as
select * from (values
  ('admin', 'QA ADMIN', 'NUR AISYAH RAHMAN'),
  ('fresh', 'QA FRESH REPORTER', 'TAN JIA EN'),
  ('active', 'QA ACTIVE REPORTER', 'MUHAMMAD HAZIQ AZMAN'),
  ('collector', 'QA FRAME COLLECTOR', 'LIM YI XUAN'),
  ('suspended', 'QA SUSPENDED REPORTER', 'PRIYA SURESH'),
  ('appeals', 'QA APPEALS REPORTER', 'GOH JUN WEI')
) as names(handle, old_name, new_name);

create temporary table demo_accounts on commit drop as
select u.id, names.old_name, names.new_name
from auth.users u join demo_names names on u.email = 'fashilitty.qa.' || names.handle || '@example.com'
where u.raw_app_meta_data ->> 'fashilitty_qa' = 'submission-v1';

update public.profiles p set full_name = a.new_name
from demo_accounts a where p.id = a.id and p.full_name = a.old_name;

update public.technicians t set full_name = names.new_name
from (values
  ('6d6c1f31-dc0d-45cb-950c-000000000001'::uuid, 'QA ARIF', 'MOHD ARIF HASSAN'),
  ('6d6c1f31-dc0d-45cb-950c-000000000002'::uuid, 'QA MEI', 'CHONG MEI LING'),
  ('6d6c1f31-dc0d-45cb-950c-000000000003'::uuid, 'QA KUMAR', 'RAJESH KUMAR'),
  ('6d6c1f31-dc0d-45cb-950c-000000000004'::uuid, 'QA LINA', 'NURUL LINDA ISMAIL')
) as names(id, old_name, new_name)
where t.id = names.id and t.full_name = names.old_name;

create temporary table demo_reports on commit drop as
select r.id, r.title as old_title, r.location,
  regexp_replace(r.title, '^\[QA FASHILITTY [ACRS][0-9]{2}\] ', '') as stripped_title,
  substring(r.title from '^\[QA FASHILITTY ([ACRS][0-9]{2})\] ') as case_id
from public.reports r join demo_accounts a on a.id = r.reporter_id
where r.title ~ '^\[QA FASHILITTY [ACRS][0-9]{2}\] ';

update public.reports r
set title = case d.case_id
      when 'S01' then 'Hand dryer stops after a few seconds'
      when 'S02' then 'Table rocks when someone leans on it'
      when 'S03' then 'Ceiling light above the rear row is out'
      when 'R01' then 'Water pooling near the washbasin'
      when 'R02' then 'Classroom is missing its HDMI adapter'
      when 'R03' then 'Exposed wire under a study desk'
      else d.stripped_title end,
    description = case
      when d.case_id = 'A01' and r.description = 'Issue reproduced this morning.'
        then 'The light above the whiteboard flickers every few seconds.'
      when d.case_id = 'A09' and r.description = 'Issue reproduced this morning.'
        then 'The chilled tap has been dispensing room-temperature water all morning.'
      when r.description = d.stripped_title || '. The issue was observed during normal campus use. Check the listed room or area and confirm the repair after inspection.'
        then case d.case_id
          when 'A03' then 'The screen goes black five to ten minutes after a laptop is connected by HDMI. We tried a second cable and it still happened.'
          when 'A06' then 'The door started slamming again the day after the closer was adjusted. It is loud enough to interrupt the class next door.'
          else 'I first noticed the issue earlier this week at ' || d.location || '. It was still happening when I checked again today.' end
      else r.description end
from demo_reports d where r.id = d.id;

update public.report_strikes s
set reason = 'Facilities checked the location and could not confirm the reported fault.'
from demo_reports d
where s.report_id = d.id and s.reason = 'QA moderation fixture for an unverified maintenance report.';

update public.report_events e
set note = 'Strike issued: Facilities checked the location and could not confirm the reported fault.'
from demo_reports d
where e.report_id = d.id and e.note = 'Strike issued: QA moderation fixture for an unverified maintenance report.';

update public.app_notifications n
set data = jsonb_set(n.data, '{report_title}', to_jsonb(r.title), false)
from demo_reports d join public.reports r on r.id = d.id
where n.report_id = d.id and n.data ->> 'report_title' = d.old_title;

update public.app_notifications n
set data = jsonb_set(n.data, '{actor_name}', to_jsonb(a.new_name), false)
from demo_accounts a
where n.data ->> 'actor_name' = a.old_name
  and exists (select 1 from demo_reports d where d.id = n.report_id);

update public.app_notifications n
set data = jsonb_set(n.data, '{moderation_reason}',
  to_jsonb('Facilities checked the location and could not confirm the reported fault.'::text), false)
from demo_reports d
where n.report_id = d.id and n.data ->> 'moderation_reason' = 'QA moderation fixture for an unverified maintenance report.';

select count(*) as reports_updated from demo_reports;

commit;

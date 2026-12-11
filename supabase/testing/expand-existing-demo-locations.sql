-- Run after polish-existing-demo.sql if the original reports still have QA labels.
begin;

create temporary table demo_location_updates on commit drop as
with named_cases as (
  select * from (values
    ('A01', 'Ceiling light flickers during class', 'Block H · Room H206', 'Block H · Room H101'),
    ('A02', 'Water drips under the washbasin', 'Block D · Room D303E', 'Block D · Room D202'),
    ('A03', 'Projector loses signal during lessons', 'Block K · Room K105', 'DK1'),
    ('A06', 'Door closer still slams after repair', 'Block H · Room H206', 'Block M · Room M206'),
    ('A08', 'Bench seat panel has pulled away', 'Cafeteria', 'Badminton Hall'),
    ('A09', 'Water dispenser has stopped cooling', 'Cafeteria', 'Gym'),
    ('A10', 'Desk socket cover is cracked', 'Block K · Room K105', 'DK2'),
    ('A11', 'Tap handle sticks when turned off', 'Block H · Room H206', 'Swimming Pool'),
    ('A12', 'Whiteboard tray is missing a bracket', 'Block D · Room D303E', 'Block C · Room C203'),
    ('S02', 'Table rocks when someone leans on it', 'Cafeteria', 'Block K · Room K106'),
    ('S03', 'Ceiling light above the rear row is out', 'Block H · Room H206', 'DK3'),
    ('R02', 'Classroom is missing its HDMI adapter', 'Block K · Room K105', 'DK4'),
    ('R03', 'Exposed wire under a study desk', 'Library', 'Block M · Room M104')
  ) as cases(case_id, title, old_location, new_location)
), collector_cases as (
  select 'collector' as handle, titles[1 + (n - 1) % 10] as title,
    old_locations[1 + (n - 1) / 10] as old_location,
    case
    when n between 41 and 44 then 'DK' || (n - 36)
    else format('Block %s · Room %s%s',
      blocks[1 + (n - 1) / 10], blocks[1 + (n - 1) / 10],
      case when (n - 1) % 10 < 6 then 101 + (n - 1) % 10
        else 195 + (n - 1) % 10 end)
  end as new_location
  from generate_series(1, 46) as batch(n)
  cross join (select
    array['H', 'D', 'K', 'M', 'C'] as blocks,
    array['Block H · Room H206', 'Block D · Room D303E', 'Block K · Room K105', 'Library', 'Cafeteria'] as old_locations,
    array['Loose power outlet', 'Persistent tap drip', 'Loose desk support',
      'Sticking door closer', 'Dim reading light', 'Slow floor drain', 'Broken chair backrest',
      'Noisy ventilation grille', 'Broken light switch cover', 'Low water pressure'] as titles
  ) campus
), changes as (
  select case left(case_id, 1)
      when 'A' then 'active' when 'S' then 'suspended' when 'R' then 'appeals'
    end as handle,
    title, old_location, new_location
  from named_cases
  union all
  select handle, title, old_location, new_location from collector_cases
)
select r.id, r.reporter_id, changes.old_location, changes.new_location
from changes
join auth.users u on u.email = 'fashilitty.qa.' || changes.handle || '@example.com'
join public.reports r on r.reporter_id = u.id
  and r.title = changes.title and r.location = changes.old_location
where u.raw_app_meta_data ->> 'fashilitty_qa' = 'submission-v1'
  and changes.old_location <> changes.new_location;

update public.reports r
set location = d.new_location,
    description = case
      when r.description like '%I first noticed % earlier this week at ' || d.old_location || '.%'
        then replace(r.description, d.old_location, d.new_location)
      else r.description end
from demo_location_updates d where r.id = d.id;

update public.point_transactions p
set metadata = jsonb_set(p.metadata, '{location}', to_jsonb(d.new_location), false)
from demo_location_updates d
where p.report_id = d.id and p.metadata ->> 'location' = d.old_location;

update public.withheld_report_points p
set metadata = jsonb_set(p.metadata, '{location}', to_jsonb(d.new_location), false)
from demo_location_updates d
where p.report_id = d.id and p.metadata ->> 'location' = d.old_location;

do $$
declare
  affected_reporter uuid;
begin
  for affected_reporter in select distinct reporter_id from demo_location_updates loop
    perform public.refresh_reward_achievements(affected_reporter);
  end loop;
end;
$$;

select count(*) as reports_updated from demo_location_updates;

commit;

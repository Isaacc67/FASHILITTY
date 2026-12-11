-- Run in the Supabase SQL Editor. true clears EVERY report in this project.
-- Default false clears reports belonging to the dedicated QA accounts only.
-- Review evidence paths first and use the Storage dashboard to remove files.
begin;

lock table public.reports in share row exclusive mode;

create temporary table qa_cleanup_targets on commit drop as
with options as (select false as clear_all_reports)
select r.id, r.reporter_id, r.evidence_path
from public.reports r
cross join options
where options.clear_all_reports or exists (
  select 1 from auth.users u
  where u.id = r.reporter_id
    and u.raw_app_meta_data ->> 'fashilitty_qa' = 'submission-v1'
    and u.email in (
      'fashilitty.qa.fresh@example.com', 'fashilitty.qa.active@example.com',
      'fashilitty.qa.collector@example.com', 'fashilitty.qa.suspended@example.com',
      'fashilitty.qa.appeals@example.com', 'creamy@example.com'
    )
);

create temporary table qa_cleanup_users on commit drop as
select reporter_id as user_id from qa_cleanup_targets
union
select p.user_id from public.point_transactions p join qa_cleanup_targets t on t.id = p.report_id;

-- The ledger restricts report deletion. Comments, activity, strikes, withheld
-- points and report notifications follow their existing cascading foreign keys.
delete from public.point_transactions p using qa_cleanup_targets t where p.report_id = t.id;
delete from public.reports r using qa_cleanup_targets t where r.id = t.id;

with balances as (
  select affected.user_id, coalesce(sum(p.points), 0)::integer as total
  from qa_cleanup_users affected
  left join public.point_transactions p on p.user_id = affected.user_id
  group by affected.user_id
)
update public.reward_profiles profile
set total_points = balances.total,
    equipped_frame = case when balances.total < case profile.equipped_frame
      when 'helper' then 200 when 'contributor' then 600
      when 'champion' then 1500 when 'hero' then 3000 else 0 end
      then 'none' else profile.equipped_frame end,
    updated_at = now()
from balances where profile.user_id = balances.user_id;

do $$
declare
  affected_user uuid;
begin
  for affected_user in select user_id from qa_cleanup_users loop
    perform public.refresh_reward_achievements(affected_user);
  end loop;
end;
$$;

select count(*) as removed_reports,
       coalesce(array_agg(distinct t.evidence_path) filter (
         where t.evidence_path is not null and not exists (
           select 1 from public.reports remaining where remaining.evidence_path = t.evidence_path
         )
       ), array[]::text[]) as evidence_paths_to_remove_from_report_images
from qa_cleanup_targets t;

commit;

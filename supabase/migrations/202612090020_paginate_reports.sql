begin;

create index reports_reporter_number_idx on public.reports (reporter_id, report_number desc);

create function public.list_report_page(
  status_filter text, priority_filter text, category_filter text,
  technician_filter text, escalated_only boolean, search_term text,
  before_number bigint
)
returns setof public.reports
language sql stable security invoker set search_path = ''
as $$
  select r.*
  from public.reports r
  where (before_number is null or r.report_number < before_number)
    and (r.reporter_id = (select auth.uid()) or
      (select public.current_app_role()) = 'administrator')
    and (status_filter is null or
      case when status_filter = 'open' then r.status not in ('resolved', 'rejected')
        else r.status = status_filter end)
    and (priority_filter is null or r.priority::text = priority_filter)
    and (category_filter is null or r.category = category_filter)
    and (technician_filter is null or
      case when technician_filter = 'unassigned' then r.assigned_technician_id is null
        else r.assigned_technician_id::text = technician_filter end)
    and (not escalated_only or r.is_escalated)
    and (search_term = '' or
      strpos(lower(r.title), lower(search_term)) > 0 or
      strpos(lower(r.location), lower(search_term)) > 0 or
      strpos(lower('TC-' || r.report_number), lower(search_term)) > 0)
  order by r.report_number desc
  limit 21
$$;

create function public.get_admin_report_summary()
returns jsonb
language sql stable security invoker set search_path = ''
as $$
  select jsonb_build_object(
    'total', count(*),
    'open', count(*) filter (where status not in ('resolved', 'rejected')),
    'resolved', count(*) filter (where status = 'resolved'),
    'escalated', count(*) filter (where is_escalated and status not in ('resolved', 'rejected')),
    'categories', coalesce(to_jsonb(array_agg(distinct category order by category)), '[]'::jsonb)
  )
  from public.reports
  where (select public.current_app_role()) = 'administrator'
$$;

revoke all on function public.list_report_page(text,text,text,text,boolean,text,bigint),
  public.get_admin_report_summary() from public, anon;
grant execute on function public.list_report_page(text,text,text,text,boolean,text,bigint),
  public.get_admin_report_summary() to authenticated;

commit;

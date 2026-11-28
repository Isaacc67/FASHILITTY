create or replace function public.registration_status(
  requested_id text,
  requested_email text
)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  member public.institutional_members%rowtype;
begin
  select *
  into member
  from public.institutional_members
  where institutional_id = upper(trim(requested_id));

  if not found then
    return 'unknown_id';
  end if;

  if not member.active then
    return 'inactive';
  end if;

  if member.claimed_by is not null then
    return 'duplicate';
  end if;

  if lower(member.email::text) <> lower(trim(requested_email)) then
    return 'email_mismatch';
  end if;

  return 'available';
end;
$$;

revoke all on function public.registration_status(text, text) from public;
grant execute on function public.registration_status(text, text) to anon, authenticated;

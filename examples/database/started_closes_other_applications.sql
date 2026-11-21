-- =====================================================================
-- Migration 54: a person who started work is not waited for anywhere else.
--
-- Since 20 Nov 2026 a person offered to a client for another vacancy gets a second application
-- (the first one stays). So one person can stand on two boards. They can not work in two places:
-- when one application reaches "started work", the same moment
--   1. the person's other open applications go to "reserve" (not "rejected": nobody refused them,
--      they are simply busy; from the reserve they can be taken again when they leave);
--   2. CVs of this person still waiting at OTHER clients are marked "withdrawn", so they do not
--      hang on Today as "a CV without an answer". Telling the client is the manager's part.
-- Both are written into the history as done by the system, so they are not counted as a manager's
-- decisions in the team numbers. Nothing happens on "approved": between approval and the first day
-- a person can still fall through, and the second application is worth keeping.
-- =====================================================================

-- a new outcome of an offer to a client
do $$
declare c text;
begin
  for c in select conname from pg_constraint
            where conrelid = 'public.client_submissions'::regclass and contype = 'c' and pg_get_constraintdef(oid) like '%outcome%'
  loop execute format('alter table public.client_submissions drop constraint %I', c); end loop;
end $$;
alter table public.client_submissions
  add constraint client_submissions_outcome_check check (outcome in ('sent', 'interview', 'accepted', 'declined', 'withdrawn'));

create or replace function private.started_closes_others()
returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  who    text := current_setting('app.actor', true);
  claims text := current_setting('request.jwt.claims', true);
  sub    text := current_setting('request.jwt.claim.sub', true);
  client uuid;
begin
  select v.client_id into client from public.vacancies v where v.id = new.vacancy_id;
  -- the history takes a signed-in manager as the author; for these two changes the author is the system
  perform set_config('app.actor', 'system', true);
  perform set_config('request.jwt.claims', '', true);
  perform set_config('request.jwt.claim.sub', '', true);

  update public.applications a set status = 'reserve'
   where a.candidate_id = new.candidate_id and a.agency_id = new.agency_id and a.id <> new.id
     and a.status in ('new', 'review', 'interview', 'submitted', 'approved', 'documents_signed');

  -- an offer with a vacancy: any other vacancy; an offer without one: any other client
  update public.client_submissions s set outcome = 'withdrawn'
   where s.candidate_id = new.candidate_id and s.agency_id = new.agency_id and s.outcome in ('sent', 'interview')
     and case when s.vacancy_id is not null then s.vacancy_id is distinct from new.vacancy_id
              else s.client_id is distinct from client end;

  perform set_config('app.actor', coalesce(who, ''), true);
  perform set_config('request.jwt.claims', coalesce(claims, ''), true);
  perform set_config('request.jwt.claim.sub', coalesce(sub, ''), true);
  return null;
exception when others then
  -- whatever went wrong, the manager's login is put back before the error goes up
  perform set_config('app.actor', coalesce(who, ''), true);
  perform set_config('request.jwt.claims', coalesce(claims, ''), true);
  perform set_config('request.jwt.claim.sub', coalesce(sub, ''), true);
  raise;
end $$;
revoke all on function private.started_closes_others() from public, anon, authenticated;

drop trigger if exists applications_started_closes_others on public.applications;
create trigger applications_started_closes_others
  after update of status on public.applications
  for each row when (new.status = 'started' and old.status is distinct from new.status)
  execute function private.started_closes_others();

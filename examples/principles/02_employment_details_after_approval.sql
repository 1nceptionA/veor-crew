-- =====================================================================
-- Data minimisation: date of birth, personal code and address are
-- needed to employ someone, not to look at an application. By default
-- they can be filled in only once the person is approved (approved,
-- documents signed, started work). An agency can knowingly allow them
-- at any stage in its settings.
-- =====================================================================

alter table public.agencies
  add column onboarding_fields_any_stage boolean not null default false;

grant update (onboarding_fields_any_stage) on public.agencies to authenticated;

create or replace function private.onboarding_allowed(p_candidate uuid, p_agency uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce((select onboarding_fields_any_stage from public.agencies where id = p_agency), false)
      or exists (select 1 from public.applications
                 where candidate_id = p_candidate
                   and status in ('approved', 'documents_signed', 'started'))
$$;

create or replace function private.onboarding_fields_guard()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  added boolean;
begin
  -- clearing a value is always allowed; only adding or changing one is checked
  if tg_op = 'INSERT' then
    added := new.birth_date is not null or new.personal_code is not null or new.address is not null;
  else
    added := (new.birth_date    is not null and new.birth_date    is distinct from old.birth_date)
          or (new.personal_code is not null and new.personal_code is distinct from old.personal_code)
          or (new.address       is not null and new.address       is distinct from old.address);
  end if;
  if not added or private.onboarding_allowed(new.id, new.agency_id) then
    return new;
  end if;
  -- merging two cards: quietly keep what the card had instead of failing
  if tg_op = 'UPDATE' and current_setting('app.merging', true) = 'on' then
    new.birth_date := old.birth_date;
    new.personal_code := old.personal_code;
    new.address := old.address;
    return new;
  end if;
  raise exception 'onboarding_fields_locked'
    using errcode = 'P0001',
          hint = 'Date of birth, personal code and address can be added after the candidate is approved.';
end $$;

create trigger candidates_onboarding_fields before insert or update on public.candidates
  for each row execute function private.onboarding_fields_guard();

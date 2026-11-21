-- ============================================================================
-- Excerpt: how agencies are kept apart by the database itself.
-- Every table carries agency_id; Row Level Security decides what a signed-in
-- manager can see or change, whatever the app or an API call asks for.
-- (From the first migration of the private repository.)
-- ============================================================================


-- ---------------------------------------------------------------------
-- Access helpers
-- ---------------------------------------------------------------------
create or replace function private.is_member(target_agency uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.agency_members m
    where m.agency_id = target_agency and m.user_id = (select auth.uid())
  );
$$;

create or replace function private.is_owner(target_agency uuid)
returns boolean
language sql stable security definer set search_path = ''
as $$
  select exists (
    select 1 from public.agency_members m
    where m.agency_id = target_agency and m.user_id = (select auth.uid()) and m.role = 'owner'
  );
$$;

create or replace function private.current_member_id(target_agency uuid)
returns uuid
language sql stable security definer set search_path = ''
as $$
  select m.id from public.agency_members m
  where m.agency_id = target_agency and m.user_id = (select auth.uid());
$$;

grant usage on schema private to authenticated;


-- Row Level Security
-- ---------------------------------------------------------------------
alter table public.agencies       enable row level security;
alter table public.agency_members enable row level security;
alter table public.clients        enable row level security;
alter table public.vacancies      enable row level security;
alter table public.candidates     enable row level security;
alter table public.applications   enable row level security;
alter table public.notes          enable row level security;
alter table public.files          enable row level security;
alter table public.audit_log      enable row level security;
alter table public.bot_sessions   enable row level security;   -- no policies: service role only

-- agencies: members read, owner edits settings
create policy agencies_select on public.agencies for select to authenticated
  using (private.is_member(id));
create policy agencies_update on public.agencies for update to authenticated
  using (private.is_owner(id)) with check (private.is_owner(id));

-- members: everyone in the agency sees the team, owner manages it
create policy members_select on public.agency_members for select to authenticated
  using (private.is_member(agency_id));
create policy members_insert on public.agency_members for insert to authenticated
  with check (private.is_owner(agency_id));
create policy members_update on public.agency_members for update to authenticated
  using (private.is_owner(agency_id)) with check (private.is_owner(agency_id));
create policy members_delete on public.agency_members for delete to authenticated
  using (private.is_owner(agency_id));

-- day-to-day tables: any member of the agency can read and write
do $$
declare t text;
begin
  foreach t in array array['clients','vacancies','candidates','applications','notes','files'] loop
    execute format('create policy %1$s_select on public.%1$s for select to authenticated using (private.is_member(agency_id))', t);
    execute format('create policy %1$s_insert on public.%1$s for insert to authenticated with check (private.is_member(agency_id))', t);
    execute format('create policy %1$s_update on public.%1$s for update to authenticated using (private.is_member(agency_id)) with check (private.is_member(agency_id))', t);
  end loop;
  -- deleting is limited: candidates only by the owner (GDPR erasure), the rest by any member
  foreach t in array array['clients','vacancies','applications','notes','files'] loop
    execute format('create policy %1$s_delete on public.%1$s for delete to authenticated using (private.is_member(agency_id))', t);
  end loop;
end $$;

create policy candidates_delete on public.candidates for delete to authenticated
  using (private.is_owner(agency_id));

-- audit log: read-only for members, written only by triggers
create policy audit_select on public.audit_log for select to authenticated
  using (private.is_member(agency_id));

-- notes keep their author honest: a manager can only write notes in their own name
create policy notes_author on public.notes as restrictive for insert to authenticated
  with check (author_member_id = private.current_member_id(agency_id));

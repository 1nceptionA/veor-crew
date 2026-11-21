-- The nightly rebuild of the public demo must never change anything that belongs to another agency.
-- demo_test.sql compares counts; this test compares every row: a fingerprint of each table is taken for
-- everything that is NOT the demo agency, the rebuild runs (twice, as on two nights), and the fingerprints
-- must be the same to the byte. It also checks that what a manager deleted stays deleted.
-- Run on a fresh local database (all migrations + seed):  psql -f demo_isolation_test.sql
\set ON_ERROR_STOP 0
create temp table r (name text, ok boolean);
create or replace function pg_temp.fails(q text, want text) returns boolean language plpgsql as $$
begin execute q; return false; exception when others then return sqlerrm like '%' || want || '%'; end $$;
create temp table ids as
  select (select id from agencies where slug = 'lumi-demo') demo, (select id from agencies where slug = 'lumi') lumi;

-- one fingerprint per table: all rows that do not belong to the demo agency, in a fixed order
create or replace function pg_temp.prints() returns table (tbl text, n bigint, print text) language plpgsql as $$
declare t record; q text; demo uuid := (select demo from ids);
begin
  for t in
    select c.oid::regclass::text as name, n.nspname, c.relname,
           exists (select 1 from pg_attribute a where a.attrelid = c.oid and a.attname = 'agency_id' and not a.attisdropped) as has_agency
      from pg_class c join pg_namespace n on n.oid = c.relnamespace
     where c.relkind = 'r' and n.nspname in ('public', 'private')
     order by 1
  loop
    q := format('select %L, count(*), coalesce(md5(string_agg(x::text, ''|'' order by x::text)), '''') from %s x where %s',
      t.name, t.name,
      case when t.has_agency then format('x.agency_id is distinct from %L', demo)
           when t.relname = 'agencies' then format('x.id <> %L', demo)
           -- the queue of files to remove has no agency column: a path starts with the agency id
           when t.relname = 'storage_cleanup' then format('x.path not like %L', demo || '/%')
           else 'true' end);
    return query execute q;
  end loop;
  -- the files themselves and the logins
  return query select 'storage.objects'::text, count(*), coalesce(md5(string_agg(o.bucket_id || '/' || o.name, '|' order by o.bucket_id, o.name)), '')
                 from storage.objects o where o.name not like demo || '/%';
  return query select 'auth.users'::text, count(*), coalesce(md5(string_agg(u.id::text || coalesce(u.email, ''), '|' order by u.id)), '') from auth.users u;
end $$;

-- ---------- the other agency gets a life of its own ----------
select set_config('app.actor', 'system', false);
-- two letters in its spam; the manager deletes one of them for good
insert into candidates (id, agency_id, full_name, email, consent_version)
select '00000000-0000-4000-8000-00000000a001', lumi, 'Spam Sender One', 'one@spam.example', 'mail' from ids;
insert into candidates (id, agency_id, full_name, email, consent_version)
select '00000000-0000-4000-8000-00000000a002', lumi, 'Spam Sender Two', 'two@spam.example', 'mail' from ids;
insert into applications (id, agency_id, candidate_id, source, status, ai_flags, intake_ref, created_at)
select '00000000-0000-4000-8000-00000000b001', lumi, '00000000-0000-4000-8000-00000000a001', 'email', 'spam', array['spam:advertising'], 'mail:aaa:1', now() - interval '20 days' from ids;
insert into applications (id, agency_id, candidate_id, source, status, ai_flags, intake_ref, created_at)
select '00000000-0000-4000-8000-00000000b002', lumi, '00000000-0000-4000-8000-00000000a002', 'email', 'spam', array['spam:advertising'], 'mail:bbb:1', now() - interval '3 days' from ids;
-- a file of the other agency in the storage and one of its files already waiting for removal
insert into storage.objects (bucket_id, name) select 'candidate-files', lumi || '/keep/cv.pdf' from ids;
insert into storage_cleanup (bucket, path) select 'candidate-files', lumi || '/old/gone.pdf' from ids;
-- a visitor of the demo leaves something behind, so the rebuild has real work to do
insert into candidates (agency_id, full_name, consent_version) select demo, 'Visitor Was Here', 'manual' from ids;
insert into storage.objects (bucket_id, name) select 'candidate-files', demo || '/visitor/x.pdf' from ids;

select (private.spam_remove((select lumi from ids), array['00000000-0000-4000-8000-00000000b001'::uuid], null) ->> 'deleted')::int as deleted \gset
insert into r select 'the manager''s delete removes the row itself, not only hides it',
  :deleted = 1 and (select count(*) = 0 from applications where id = '00000000-0000-4000-8000-00000000b001')
  and (select count(*) = 0 from candidates where id = '00000000-0000-4000-8000-00000000a001');

create temp table before as select * from pg_temp.prints();
insert into r select 'there is something to compare: the other agencies have people, applications and history',
  (select bool_and(n > 0) from before where tbl in ('candidates', 'applications', 'audit_log', 'agency_members', 'vacancies', 'clients', 'agencies'));

-- ---------- two nights ----------
select private.demo_reset_all() is not null as first_night \gset
create temp table after1 as select * from pg_temp.prints();
select private.demo_reset_all() is not null as second_night \gset
create temp table after2 as select * from pg_temp.prints();

insert into r select 'the rebuild ran and did its work in the demo',
  :'first_night'::boolean and :'second_night'::boolean
  and (select count(*) = 0 from candidates where full_name = 'Visitor Was Here')
  and (select count(*) = 25 from candidates where agency_id = (select demo from ids));
insert into r select 'after the first night no row of any other agency changed, in any table',
  (select count(*) = 0 from before b full join after1 a using (tbl) where b.print is distinct from a.print or b.n is distinct from a.n);
insert into r select 'after the second night as well',
  (select count(*) = 0 from before b full join after2 a using (tbl) where b.print is distinct from a.print or b.n is distinct from a.n);
insert into r select 'what the manager deleted stays deleted; what was left in the spam is still there',
  (select count(*) = 0 from applications where id = '00000000-0000-4000-8000-00000000b001')
  and (select count(*) = 1 from applications where id = '00000000-0000-4000-8000-00000000b002' and status = 'spam');
insert into r select 'the other agency''s file is not queued for removal; its own queue is as it was',
  (select count(*) = 0 from storage_cleanup q, ids where q.path = ids.lumi || '/keep/cv.pdf')
  and (select count(*) = 1 from storage_cleanup q, ids where q.path = ids.lumi || '/old/gone.pdf');
-- pg_cron is there on Supabase and not on a bare local database: the schedule is checked where it exists
create or replace function pg_temp.schedule_ok() returns boolean language plpgsql as $$
declare ok boolean;
begin
  if to_regclass('cron.job') is null then return true; end if;
  execute $q$select count(*) = 1 and bool_and(command ~* '^\s*select\s+private\.demo_reset_all\(\)\s*;?\s*$') from cron.job where jobname = 'demo-reset'$q$ into ok;
  return ok;
end $$;
insert into r select 'the nightly schedule calls the rebuild of demo agencies and nothing else', pg_temp.schedule_ok();
insert into r select 'an agency without the demo mark is refused by the rebuild itself',
  (select count(*) = 1 from agencies where is_demo)
  and pg_temp.fails($$select private.demo_reset((select lumi from ids))$$, 'not a demo agency');

\set expected 9
select case when bool_and(ok) and count(*) filter (where ok is null) = 0 and count(*) = :expected then 'ALL OK' else 'FAILED' end,
       count(*), :expected as expected, string_agg(name, '; ') filter (where ok is not true) from r;
-- when a fingerprint differs, this names the table
select 'CHANGED: ' || tbl from before b full join after2 a using (tbl) where b.print is distinct from a.print or b.n is distinct from a.n;

-- crash_reports: the server bounds how fast it can fill, and a burst is
-- trimmed within the hour instead of within ninety days.
--
-- Until now the client was the only thing between one looping browser and the
-- 500 MB ceiling of a free-plan project the shipping app shares: one burst
-- reached 204,539 rows / 293 MB in four hours, and prune_telemetry_job() only
-- removes rows older than 90 days, once a night.
--
-- 1. A BEFORE INSERT trigger that DROPS (returns NULL, no error -- an error
--    would make a crashing client log and retry) a row when:
--      * the same user sent the same error text in the last 60 s;
--      * the same user has sent 60 rows in the last 10 minutes;
--      * 600 rows have arrived from everyone in the last hour.
--    Largest real bursts measured 2026-12-14: 102 rows / user / 10 min,
--    136 rows / hour -- both the identical-error loops this exists to stop.
--    A dropped row is counted, not lost silently: crash_reports_dropped keeps
--    one row per hour with the number refused, so an admin can see a storm.
-- 2. crash_reports_trim_job(), hourly: if the table holds more than 20,000
--    rows, delete the oldest down to 20,000 (in bounded batches).
--
-- Approved by Jean 2026-12-14, applied from the M3 project.

create index if not exists crash_reports_user_recent_idx
  on public.crash_reports (user_id, created_at desc);

create table if not exists public.crash_reports_dropped (
  hour timestamptz primary key,
  dropped integer not null default 0
);
alter table public.crash_reports_dropped enable row level security;
revoke all on public.crash_reports_dropped from anon, authenticated;
grant select on public.crash_reports_dropped to authenticated;
drop policy if exists crash_reports_dropped_select_platform_admin on public.crash_reports_dropped;
create policy crash_reports_dropped_select_platform_admin
  on public.crash_reports_dropped for select to authenticated
  using (public.is_platform_admin());

comment on table public.crash_reports_dropped is
  'Rows refused by crash_reports_throttle, per hour. 20261214104000.';

create or replace function public.crash_reports_throttle()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_now timestamptz := now();
  v_drop boolean := false;
begin
  if exists (
    select 1 from public.crash_reports c
     where c.user_id is not distinct from new.user_id
       and c.created_at > v_now - interval '60 seconds'
       and c.error = new.error
  ) then
    v_drop := true;
  elsif (select count(*) from (
           select 1 from public.crash_reports c
            where c.user_id is not distinct from new.user_id
              and c.created_at > v_now - interval '10 minutes'
            limit 60) x) >= 60 then
    v_drop := true;
  elsif (select count(*) from (
           select 1 from public.crash_reports c
            where c.created_at > v_now - interval '1 hour'
            limit 600) y) >= 600 then
    v_drop := true;
  end if;

  if v_drop then
    insert into public.crash_reports_dropped as d (hour, dropped)
    values (date_trunc('hour', v_now), 1)
    on conflict (hour) do update set dropped = d.dropped + 1;
    return null;
  end if;
  return new;
end;
$$;

revoke all on function public.crash_reports_throttle() from public, anon, authenticated;

drop trigger if exists crash_reports_throttle on public.crash_reports;
create trigger crash_reports_throttle
  before insert on public.crash_reports
  for each row execute function public.crash_reports_throttle();

create or replace function public.crash_reports_trim_job(
  p_keep integer default 20000,
  p_batch integer default 5000)
returns integer
language plpgsql
security definer
set search_path = public
as $$
declare
  v_total integer;
  v_excess integer;
  v_done integer := 0;
  v_c integer;
begin
  select count(*) into v_total from public.crash_reports;
  v_excess := v_total - p_keep;
  while v_excess > 0 loop
    delete from public.crash_reports
     where id in (select id from public.crash_reports
                   order by created_at asc
                   limit least(v_excess, p_batch));
    get diagnostics v_c = row_count;
    exit when v_c = 0;
    v_done := v_done + v_c;
    v_excess := v_excess - v_c;
  end loop;
  delete from public.crash_reports_dropped
   where hour < now() - interval '90 days';
  return v_done;
end;
$$;

revoke all on function public.crash_reports_trim_job(integer, integer) from public, anon, authenticated;

do $$
begin
  if exists (select 1 from cron.job where jobname = 'trim-crash-reports') then
    perform cron.unschedule('trim-crash-reports');
  end if;
  perform cron.schedule('trim-crash-reports', '23 * * * *',
                        'select public.crash_reports_trim_job()');
end;
$$;

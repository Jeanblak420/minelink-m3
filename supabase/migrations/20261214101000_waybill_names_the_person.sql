-- The waybill names a person the way every other surface does: the employee's
-- first + last name, not profiles.display_name.
--
-- display_name is a free-form label the user (or an import) set, and it is not
-- a person's name: "Controller Test" signed a waybill as "Controller", and the
-- 2026-10 throwaway accounts wrote "AB mine" (a company-sounding label) into
-- DISPATCHED BY. The waybill is the document that governs the hand-off, so it
-- must carry the name the rest of the product shows for that person
-- (list_vehicle_drivers, list_request_allocated_trucks, add_vehicle_driver,
-- list_compliance_documents all use employees.first_name || last_name).
--
-- One helper, used by both signing sites:
--   record_truck_load -> waybill.dispatched_by (Load Controller)
--   record_pod        -> waybill.received_by   (driver)
-- display_name stays as the fallback for a user with no employee row (the
-- platform admins), and the literal defaults stay last.
--
-- Waybills already printed are left as they were printed.
--
-- Approved by Jean 2026-12-14, applied from the M3 project. Both functions are
-- patched from the catalog with each anchor asserted exactly once.

create or replace function public.person_display_name(p_user_id uuid)
returns text
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    (select nullif(trim(coalesce(e.first_name, '') || ' ' || coalesce(e.last_name, '')), '')
       from public.employees e
      where e.user_id = p_user_id
      order by (e.status = 'active') desc, e.updated_at desc nulls last
      limit 1),
    (select nullif(trim(p.display_name), '') from public.profiles p where p.id = p_user_id)
  );
$$;

comment on function public.person_display_name(uuid) is
  'The name a person is shown by on documents: employee first + last name, else profiles.display_name. 20261214101000.';

-- Internal only: its callers are SECURITY DEFINER. Granting it to
-- `authenticated` would let any signed-in user resolve a name from a user id.
revoke all on function public.person_display_name(uuid) from public, anon, authenticated;

do $mig$
declare
  v_def text;
  v_anchor text;
  v_hits int;
begin
  -- record_truck_load: DISPATCHED BY
  v_def := pg_get_functiondef(
    'public.record_truck_load(uuid,numeric,text,jsonb,jsonb)'::regprocedure);
  v_anchor := $a$v_actor_name := coalesce((select display_name from public.profiles where id = auth.uid()), 'Load Controller');$a$;
  v_hits := (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor);
  if v_hits <> 1 then
    raise exception 'record_truck_load name anchor found % times, expected 1', v_hits;
  end if;
  execute replace(v_def, v_anchor,
    $n$v_actor_name := coalesce(public.person_display_name(auth.uid()), 'Load Controller');$n$);

  -- record_pod: RECEIVED BY
  select pg_get_functiondef(p.oid) into v_def
    from pg_proc p
   where p.pronamespace = 'public'::regnamespace and p.proname = 'record_pod';
  if (select count(*) from pg_proc where pronamespace = 'public'::regnamespace and proname = 'record_pod') <> 1 then
    raise exception 'expected exactly one record_pod overload';
  end if;
  v_anchor := $a$(select display_name from public.profiles where id = auth.uid()), 'Driver');$a$;
  v_hits := (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor);
  if v_hits <> 1 then
    raise exception 'record_pod name anchor found % times, expected 1', v_hits;
  end if;
  execute replace(v_def, v_anchor,
    $n$public.person_display_name(auth.uid()), 'Driver');$n$);
end;
$mig$;

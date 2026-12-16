-- Driver notices name the loading and offloading points as words, without the
-- map link the point text carries.
--
-- A saved point reads "13 Westway Rd, Fourways, Sandton, 2055 —
-- https://www.google.com/maps?q=-26.03,27.99". Both driver notices
-- (accept_request_dispatch since 20261214105000, add_vehicle_driver since
-- 20260715100000) pasted that whole string into a phone notification, link
-- and all. The Trip screen already opens the map from the point itself, so the
-- notice only needs the place.
--
-- public.point_label(text) strips a trailing " — <url>" (em dash, en dash or
-- hyphen). Applied by patching both functions from the catalog, each anchor
-- asserted exactly once.
--
-- Approved by Jean 2026-12-14, applied from the M3 project.

create or replace function public.point_label(p_point text)
returns text
language sql
immutable
set search_path = public
as $$
  select nullif(trim(regexp_replace(coalesce(p_point, ''),
                                    '\s*[—–-]\s*https?://\S+\s*$', '')), '');
$$;

comment on function public.point_label(text) is
  'A loading/offloading point without its trailing map link, for notification text. 20261214105500.';

do $mig$
declare
  v_def text;
  v_old text;
  v_new text;
  v_hits int;
begin
  -- accept_request_dispatch
  v_def := pg_get_functiondef('public.accept_request_dispatch(uuid,uuid[])'::regprocedure);
  foreach v_old in array array[
    $a$case when v_req.loading_point is not null then ' from ' || v_req.loading_point else '' end$a$,
    $a$case when v_req.offloading_point is not null then ' -> ' || v_req.offloading_point else '' end$a$]
  loop
    v_hits := (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old);
    if v_hits <> 1 then
      raise exception 'accept_request_dispatch anchor found % times: %', v_hits, v_old;
    end if;
  end loop;
  v_def := replace(v_def,
    $a$case when v_req.loading_point is not null then ' from ' || v_req.loading_point else '' end$a$,
    $n$case when public.point_label(v_req.loading_point) is not null then ' from ' || public.point_label(v_req.loading_point) else '' end$n$);
  v_def := replace(v_def,
    $a$case when v_req.offloading_point is not null then ' -> ' || v_req.offloading_point else '' end$a$,
    $n$case when public.point_label(v_req.offloading_point) is not null then ' -> ' || public.point_label(v_req.offloading_point) else '' end$n$);
  execute v_def;

  -- add_vehicle_driver
  v_def := pg_get_functiondef('public.add_vehicle_driver(uuid,uuid)'::regprocedure);
  foreach v_old in array array[
    $a$case when v_order.loading_point is not null then ' from ' || v_order.loading_point else '' end$a$,
    $a$case when v_order.offloading_point is not null then ' -> ' || v_order.offloading_point else '' end$a$]
  loop
    v_hits := (length(v_def) - length(replace(v_def, v_old, ''))) / length(v_old);
    if v_hits <> 1 then
      raise exception 'add_vehicle_driver anchor found % times: %', v_hits, v_old;
    end if;
  end loop;
  v_def := replace(v_def,
    $a$case when v_order.loading_point is not null then ' from ' || v_order.loading_point else '' end$a$,
    $n$case when public.point_label(v_order.loading_point) is not null then ' from ' || public.point_label(v_order.loading_point) else '' end$n$);
  v_def := replace(v_def,
    $a$case when v_order.offloading_point is not null then ' -> ' || v_order.offloading_point else '' end$a$,
    $n$case when public.point_label(v_order.offloading_point) is not null then ' -> ' || public.point_label(v_order.offloading_point) else '' end$n$);
  execute v_def;
end;
$mig$;

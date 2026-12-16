-- Once a route exists, the ROUTE's seal_required is the only one, and the
-- request's copy follows it.
--
-- The mine floor (record_truck_load) and the transporter's sheet read
-- routes.seal_required. link_and_dispatch_request copies the request's flag
-- onto the route ONCE, at linking; after that set_route_seal_requirement (the
-- mine or the admin) changes the route alone, and nothing carried the change
-- back. Production held route 56a1209a requiring seals against a request that
-- said it did not -- and the requester's own screens read the request.
--
-- Two triggers, so it holds whichever side is written and by whichever path
-- (RPC, the shipping app, a direct UPDATE under RLS):
--   * routes AFTER INSERT / UPDATE OF seal_required  -> copy onto the request
--   * transportation_requests BEFORE UPDATE OF seal_required -> if a route
--     exists, the request's value is forced back to the route's. Before
--     linking the request is still the requester's to edit, as it was.
-- Then a one-off reconcile of any row that has already drifted.
--
-- Approved by Jean 2026-12-14, applied from the M3 project.

create or replace function public.routes_seal_required_to_request()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.request_id is not null then
    update public.transportation_requests
       set seal_required = new.seal_required
     where id = new.request_id
       and seal_required is distinct from new.seal_required;
  end if;
  return null;
end;
$$;

create or replace function public.request_seal_required_follows_route()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_route_flag boolean;
  v_has_route boolean;
begin
  select true, r.seal_required into v_has_route, v_route_flag
    from public.routes r
   where r.request_id = new.id
   order by r.created_at
   limit 1;
  if coalesce(v_has_route, false) then
    new.seal_required := v_route_flag;
  end if;
  return new;
end;
$$;

revoke all on function public.routes_seal_required_to_request() from public, anon, authenticated;
revoke all on function public.request_seal_required_follows_route() from public, anon, authenticated;

drop trigger if exists routes_seal_required_to_request on public.routes;
create trigger routes_seal_required_to_request
  after insert or update of seal_required on public.routes
  for each row execute function public.routes_seal_required_to_request();

drop trigger if exists request_seal_required_follows_route on public.transportation_requests;
create trigger request_seal_required_follows_route
  before update of seal_required on public.transportation_requests
  for each row execute function public.request_seal_required_follows_route();

-- Reconcile what has already drifted (0 rows on 2026-12-14; kept so a replay
-- onto a drifted copy converges).
update public.transportation_requests tr
   set seal_required = r.seal_required
  from public.routes r
 where r.request_id = tr.id
   and tr.seal_required is distinct from r.seal_required;

comment on column public.transportation_requests.seal_required is
  'Before linking: the requester''s ask. Once a route exists it mirrors routes.seal_required, which is authoritative (20261214102000).';

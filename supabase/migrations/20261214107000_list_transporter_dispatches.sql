-- list_transporter_dispatches: the transporter's routes, with the request
-- detail the transporter may see -- and nothing else -- chosen on the server.
--
-- Until now a transporter read the embedded request through the row policy
-- transportation_requests_select_dispatched, which exposes the WHOLE row:
-- `rate` (the buyer's price), `price_per_ton` and `admin_notes` included. M3's
-- Dart narrowed its own select, but a policy cannot hide a column, so any
-- client holding a transporter's JWT could still `select rate`. Measured
-- 2026-08-22: the Roadhaul admin's own JWT read "950" off a buyer's request.
--
-- This RPC returns the same JSON shape the client already parses (dispatch
-- row + `transportation_requests` + `routes`), with the request reduced to an
-- explicit allow-list. A column added to the table later is absent here until
-- somebody decides the transporter should have it.
--
-- Additive: it changes no existing access. Retiring the row policy is a
-- separate step (it would also cut off any older client still embedding the
-- request directly).
--
-- Approved by Jean 2026-12-14, applied from the M3 project.

create or replace function public.list_transporter_dispatches(p_transporter_company_id uuid)
returns setof jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
begin
  if p_transporter_company_id is null
     or not (public.is_company_staff(p_transporter_company_id) or public.is_platform_admin()) then
    raise exception 'Only that transporter''s staff can list its routes';
  end if;

  return query
  select jsonb_build_object(
           'id', d.id,
           'request_id', d.request_id,
           'transporter_company_id', d.transporter_company_id,
           'status', d.status,
           'dispatched_by', d.dispatched_by,
           'dispatched_at', d.dispatched_at,
           'transporter_price_per_ton', d.transporter_price_per_ton,
           'route_id', d.route_id,
           'transportation_requests', jsonb_build_object(
             'id', r.id,
             'requesting_company_id', r.requesting_company_id,
             'buyer_company_id', r.buyer_company_id,
             'supplier_company_id', r.supplier_company_id,
             'request_type', r.request_type,
             'status', r.status,
             'payment_terms', r.payment_terms,
             'diesel', r.diesel,
             'operating_hours_24h', r.operating_hours_24h,
             'operating_start', r.operating_start,
             'operating_end', r.operating_end,
             'starting_date', r.starting_date,
             'ending_date', r.ending_date,
             'is_ongoing', r.is_ongoing,
             'loading_point', r.loading_point,
             'offloading_point', r.offloading_point,
             'commodity', r.commodity,
             'distance', r.distance,
             'tons_available', r.tons_available,
             'contract_duration', r.contract_duration,
             'num_slots', r.num_slots,
             'route_notes', r.route_notes,
             'transaction_kind', r.transaction_kind,
             'product_specifications', r.product_specifications,
             'seal_required', r.seal_required,
             'created_at', r.created_at,
             'updated_at', r.updated_at),
           'routes', case when rt.id is null then null
                          else jsonb_build_object('route_number', rt.route_number,
                                                  'seal_required', rt.seal_required) end)
    from public.request_dispatches d
    join public.transportation_requests r on r.id = d.request_id
    left join public.routes rt on rt.id = d.route_id
   where d.transporter_company_id = p_transporter_company_id
   order by d.dispatched_at desc;
end;
$$;

revoke all on function public.list_transporter_dispatches(uuid) from public, anon;
grant execute on function public.list_transporter_dispatches(uuid) to authenticated;

comment on function public.list_transporter_dispatches(uuid) is
  'A transporter''s dispatched routes with an allow-listed request (never rate, price_per_ton or admin_notes). 20261214107000.';

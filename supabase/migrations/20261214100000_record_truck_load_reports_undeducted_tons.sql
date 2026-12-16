-- record_truck_load: a load it could not take off any stockpile is no longer
-- recorded in silence.
--
-- Measured 2026-08-23 on trip 0d9c6792: the button reads "Confirm load &
-- deduct from stockpile", 34.2 t was recorded, and no stockpile_transactions
-- row was written -- the order's own pile held 0 t, the FIFO loop found nothing
-- with balance_tons > 0, `v_deducted` stayed false and nothing was raised.
-- Reachable in real operation: the controller weighs a truck out before the
-- supervisor has added the day's tonnage.
--
-- The load still records (the truck is physically loaded and must be able to
-- leave). What changes is that the shortfall -- known exactly, `v_remaining`
-- after the loop -- is:
--   * stamped on the trip as metadata.undeducted_tons (the client reads it off
--     the returned row and tells the controller),
--   * raised as a WARNING in the Postgres log,
--   * sent to the mine's supervisor/admin/management, deep-linked to the
--     order's own pile when there is one.
--
-- Approved by Jean 2026-12-14 ("you can then also address all of these
-- issues"), applied from the M3 project.
--
-- Patched from the catalog, not retyped: record_truck_load has no complete
-- definition in any one file (CLAUDE.md §6 rule 6). Every anchor is asserted to
-- occur exactly once before anything is written.

do $mig$
declare
  v_def text;
  v_anchor text;
  v_new text;
  v_hits int;
begin
  v_def := pg_get_functiondef(
    'public.record_truck_load(uuid,numeric,text,jsonb,jsonb)'::regprocedure);

  if position('undeducted_tons' in v_def) > 0 then
    raise exception 'record_truck_load already reports undeducted tons; refusing to patch twice';
  end if;

  v_anchor := E'\n\n  select id into v_recon_id from public.reconciliations';
  v_hits := (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor);
  if v_hits <> 1 then
    raise exception 'record_truck_load anchor (recon select) found % times, expected 1', v_hits;
  end if;

  v_new := $add$

  -- NOTHING LEFT UNSAID (20261214100000). Whatever the piles could not cover
  -- is stamped, logged and sent to the people who fill the stockpile.
  if v_remaining > 0 then
    update public.trips
       set metadata = coalesce(metadata, '{}'::jsonb)
             || jsonb_build_object('undeducted_tons', round(v_remaining, 3))
     where id = p_trip_id
    returning * into v_trip;

    raise warning 'record_truck_load: trip % loaded % t but % t could not be deducted from any stockpile',
      p_trip_id, v_net, round(v_remaining, 3);

    begin
      perform public.notify_company_role(
        v_txn.supplier_company_id, array['supervisorForeman', 'admin', 'management'],
        'Load recorded without stock to deduct',
        'Truck ' || coalesce(p_truck_reg, v_trip.metadata->>'truck_reg', 'at the weighbridge')
          || ' was loaded with ' || round(v_net, 2)::text || ' t for '
          || coalesce(v_buyer_name, 'the buyer') || ', but '
          || round(v_remaining, 2)::text
          || ' t could not be taken off a stockpile because none had enough on it. '
          || 'Add the tonnage that is physically on site to the order''s stockpile.',
        'truck_loaded', 'mineSupplier', 'high',
        jsonb_build_object(
          'trip_id', v_trip.id,
          'transaction_id', v_trip.transaction_id,
          'undeducted_tons', round(v_remaining, 3),
          'stockpile_id', (select s.id from public.stockpiles s
                            where v_request_id is not null and s.request_id = v_request_id
                            order by s.created_at limit 1),
          'nav_tab', 'Supervisor'),
        true);
    exception when others then
      raise warning 'record_truck_load: the undeducted-tons notice failed; the load stands: % (%)', sqlerrm, sqlstate;
    end;
  end if;$add$ || v_anchor;

  v_def := replace(v_def, v_anchor, v_new);
  execute v_def;
end;
$mig$;

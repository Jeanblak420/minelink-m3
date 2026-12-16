-- accept_request_dispatch tells every driver already on an allocated truck
-- about the trip it just scheduled for them.
--
-- Measured 2026-08-23: S6W001GP was accepted onto RT-1ADEE49D with Driver Test
-- already on it -- 0 driver notifications. The order-aware driver notice only
-- fired from add_vehicle_driver, i.e. when a driver was put on a truck that
-- already had a trip; the far more common order -- driver first, then the
-- truck is allocated to a route -- told the driver nothing. They found the
-- trip only by opening the app.
--
-- Now, per allocated truck, each driver on it (driver_assignments, up to the
-- truck's max_drivers) gets the same shape of notice add_vehicle_driver sends:
-- what to collect, from where, to where, and nav_tab 'My routes' so tapping it
-- opens the Trip tab. A failed notice never undoes the acceptance.
--
-- Approved by Jean 2026-12-14, applied from the M3 project. Patched from the
-- catalog with each anchor asserted exactly once.

do $mig$
declare
  v_def text;
  v_anchor text;
  v_hits int;
begin
  v_def := pg_get_functiondef(
    'public.accept_request_dispatch(uuid,uuid[])'::regprocedure);

  if position('v_drv record' in v_def) > 0 then
    raise exception 'accept_request_dispatch already notifies drivers; refusing to patch twice';
  end if;

  -- 1. declarations
  v_anchor := $a$v_driverless text[] := '{}';$a$;
  v_hits := (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor);
  if v_hits <> 1 then raise exception 'declare anchor found % times', v_hits; end if;
  v_def := replace(v_def, v_anchor, v_anchor || $n$
  v_drv record; v_trip_id uuid; v_drv_msg text; v_actor text;$n$);

  -- 2. keep the new trip's id, then notify the truck's drivers
  v_anchor := $a$      jsonb_build_object('truck_reg', v_vehicle.vehicle_registration_number));
  end loop;$a$;
  v_hits := (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor);
  if v_hits <> 1 then raise exception 'trip insert anchor found % times', v_hits; end if;
  v_def := replace(v_def, v_anchor, $n$      jsonb_build_object('truck_reg', v_vehicle.vehicle_registration_number))
    returning id into v_trip_id;

    -- Every driver already on this truck hears about the trip now
    -- (20261214105000), not only one added later via add_vehicle_driver.
    v_actor := coalesce(public.person_display_name(auth.uid()), 'Fleet Manager');
    v_drv_msg := 'Truck ' || v_vehicle.vehicle_registration_number
      || ' has a new trip: collect ' || coalesce(v_req.commodity, 'product')
      || case when v_req.loading_point is not null then ' from ' || v_req.loading_point else '' end
      || case when v_req.offloading_point is not null then ' -> ' || v_req.offloading_point else '' end
      || '. Check "My routes" - collect once a full load is ready on the stockpile.';
    for v_drv in
      select e.id as employee_id, e.user_id
        from public.driver_assignments da
        join public.employees e on e.id = da.driver_employee_id
       where da.vehicle_id = v_vid
         and e.user_id is not null
    loop
      begin
        perform public.create_notification_internal(
          v_drv.user_id,
          v_dispatch.transporter_company_id,
          v_drv.employee_id,
          'New trip scheduled',
          v_drv_msg,
          'fleetDriverAssigned',
          v_actor,
          auth.uid(),
          'driver',
          'transporter',
          'high',
          jsonb_build_object(
            'vehicle_id', v_vid,
            'vehicle_registration_number', v_vehicle.vehicle_registration_number,
            'trip_id', v_trip_id,
            'route_id', v_dispatch.route_id,
            'request_id', v_req.id,
            'dispatch_id', p_dispatch_id,
            'nav_tab', 'My routes'));
      exception when others then
        raise warning 'accept_request_dispatch: driver notice failed for truck %: % (%)',
          v_vehicle.vehicle_registration_number, sqlerrm, sqlstate;
      end;
    end loop;
  end loop;$n$);

  execute v_def;
end;
$mig$;

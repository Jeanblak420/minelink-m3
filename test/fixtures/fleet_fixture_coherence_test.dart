// Three fixtures describe the same four trucks, and until 2026-08-23 they gave
// two different answers about which of them was on route.
//
// `kFleetStatus` said `veh-1` was on route while its only trip (`t-1`) is
// **completed** and its own driver assignment (`va-2`) says `onRoute: false`;
// it said `veh-2` was NOT on route while `t-2` is **en route to offload** and
// `va-1` says `onRoute: true`. Whichever a screen happened to read is what it
// drew, and the transporter portal reads all three.
//
// It also set only the legacy `driverName`, never `drivers` — and
// `driversLabel`/`hasDriver` read `drivers` alone — so
// `screen-trucks-on-route-phone-dark` photographed an on-route truck as
// "No driver assigned", under a warning panel offering to assign one, while
// three fixtures next to it named its driver.
//
// This is not a test of the app. It is a test of the fixtures the pictures are
// made from, which is the only place a lie of this shape can be caught: every
// screen rendered *consistently* with the fixture it read.
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/portal/models/trip_status.dart';

import 'package:flutter_application_1/features/auth/models/user_type.dart';
import 'portal_capture_fixtures.dart';
import 'portal_tail_fixtures.dart';
import 'screen_fixtures.dart';

void main() {
  // The server's own rule (CLAUDE.md §4): a truck is on route while it holds a
  // trip that is neither completed nor cancelled. `list_transporter_fleet_
  // status` derives `on_route` this way, so a fixture that disagrees with its
  // own trips is describing a database that cannot exist.
  test('kFleetStatus.onRoute agrees with the trips it is derived from', () {
    for (final status in kFleetStatus) {
      final trips = kLogistics.trips
          .where((t) => t.vehicleId == status.vehicleId)
          .toList();
      final hasActiveTrip =
          trips.any((t) => TripStatus.parse(t.status).isActive);
      expect(
        status.onRoute,
        hasActiveTrip,
        reason: '${status.registration} (${status.vehicleId}): kFleetStatus '
            'says onRoute=${status.onRoute}, but its trips are '
            '${trips.map((t) => t.status).toList()}',
      );
    }
  });

  test('kVehicleDrivers agrees with kFleetStatus about who is out working', () {
    for (final assignment in kVehicleDrivers) {
      final status = kFleetStatus
          .firstWhere((s) => s.vehicleId == assignment.vehicleId);
      expect(
        assignment.onRoute,
        status.onRoute,
        reason: '${assignment.driverName} is on ${assignment.registration}, '
            'so the driver is on route exactly when the truck is',
      );
    }
  });

  // `driversLabel` and `hasDriver` read `drivers`, not `driverName`. Setting
  // the legacy field alone renders "No driver assigned" for a truck that has
  // one — the fault this file was written for.
  test('every truck with a driver assignment carries the `drivers` field', () {
    for (final assignment in kVehicleDrivers) {
      final status = kFleetStatus
          .firstWhere((s) => s.vehicleId == assignment.vehicleId);
      expect(
        status.hasDriver,
        isTrue,
        reason: '${assignment.registration} has assignment '
            '${assignment.assignmentId} (${assignment.driverName}), so it '
            'must not render as "No driver assigned"',
      );
      expect(
        status.drivers,
        contains(assignment.driverName),
        reason: '${assignment.driverName} is assigned to '
            '${assignment.registration} and must appear in its drivers list',
      );
    }
  });

  // The case that must STAY GREEN under any sabotage of the above: a truck
  // with genuinely nobody on it is a real operational state (nothing in
  // `accept_request_dispatch` requires a driver), and the on-route card's
  // warning panel exists to photograph it. A "fix" that gave every truck a
  // driver would pass the three tests above and delete that state.
  test('one on-route truck still has nobody rostered on it', () {
    final driverless =
        kFleetStatus.where((s) => s.onRoute && !s.hasDriver).toList();
    expect(
      driverless,
      isNotEmpty,
      reason: 'the "No driver is assigned to this truck" warning has no '
          'fixture to render against',
    );
  });

  // All three derived fleet states must be in the picture — the whole reason
  // the fleet register and the stat cards exist.
  test('the fixture fleet holds all three derived states', () {
    expect(kFleetStatus.where((s) => s.onRoute), isNotEmpty);
    expect(kFleetStatus.where((s) => s.available), isNotEmpty);
    expect(kFleetStatus.where((s) => s.inMaintenance), isNotEmpty);
  });

  // Transporter review #30 (2026-08-23). The cost rollup on the transporter's
  // own Fuel & costs screen named veh-4 "TN 55 QQ GP" — a plate that is in no
  // fleet fixture at all — while kFleetStatus says veh-4 is MN 07 PL GP.
  test('every costed vehicle carries the plate the fleet gives it', () {
    final plates = {
      for (final s in kFleetStatus) s.vehicleId: s.registration,
    };
    for (final c in kVehicleCosts) {
      expect(c.reg, plates[c.vehicleId],
          reason: '${c.vehicleId}: costed as ${c.reg}, fleet says '
              '${plates[c.vehicleId]}');
    }
  });

  // And the transporter is one company. The shell said "Roadhaul Logistics" over
  // rows naming the same transporter "Roadhaul Logistics" — and over rows
  // belonging to Northline Carriers, which a transporter's RLS-scoped reads
  // can never return.
  test('the transporter shell and its rows name one company', () {
    final self = kTransporterCompanies
        .firstWhere((c) => c.id == 'co-transporter')
        .name;
    expect(fixtureCompany(orgType: OrgType.transporter).companyName,
        startsWith(self));
    for (final r in kTransporterViewReconciliations) {
      expect(r.transporterName, self, reason: 'trip ${r.tripId}');
    }
    for (final r in kTransporterViewRawRecon) {
      expect(r.transporterName, self, reason: r.waybillNumber);
    }
    expect(kTransporterViewRawRecon, isNotEmpty);
    expect(kTransporterViewReconciliations, isNotEmpty);
    expect(kTransporterViewTracking, isNotEmpty);
    for (final r in kTransporterViewTracking) {
      expect(r.transporterNames, contains(self), reason: r.requestId);
    }
  });

  // The waybill number IS the trip reference (CLAUDE.md s4), so a load has
  // one number on every screen. kWaybills ran one step behind the rest:
  // CK 84 RT GP's 36.22 t was TRP-000121 on Trips and TRP-000123 in the
  // recon tables, the buyer's values and the earnings (seen 2026-12-14 in
  // the first transporter trips render).
  test('a load carries one reference on every screen', () {
    final txnOfTrip = {
      for (final t in kLogistics.trips) t.id: t.transactionId,
    };
    final refOfTxn = {for (final w in kWaybills) w.id: w.referenceNumber};
    for (final r in kTripReconciliations) {
      final txn = txnOfTrip[r.tripId];
      if (txn == null) continue;
      expect(refOfTxn[txn], r.reference,
          reason: 'trip ${r.tripId}: Trips says ${refOfTxn[txn]}, '
              'the reconciliation says ${r.reference}');
    }
  });

  // One truck, one haulier. The recon fixtures gave BX 09 LM NW to Northline
  // Carriers while the fleet gives it to Roadhaul as veh-3 — and reused the
  // id t-3 for Northline's load (2026-12-14).
  test('a plate belongs to one transporter', () {
    final owner = <String, String>{
      for (final s in kFleetStatus) s.registration: kTransporterSelf,
    };
    void claim(String? plate, String? by, String where) {
      if (plate == null || by == null) return;
      final prior = owner.putIfAbsent(plate, () => by);
      expect(prior, by, reason: '$plate: $prior and $by ($where)');
    }
    for (final r in kRawReconRows) {
      claim(r.truckReg, r.transporterName, 'raw ${r.waybillNumber}');
    }
    for (final r in kTripReconciliations) {
      claim(r.truckReg, r.transporterName, 'recon ${r.tripId}');
    }
  });
}

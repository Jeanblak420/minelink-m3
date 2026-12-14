import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import 'package:flutter_application_1/features/portal/models/nav_route.dart';

const _d = Distance();

/// Nearest point on [route] to [pos]: segment index, snapped point,
/// perpendicular distance (m) and cumulative distance from the route start
/// to the snapped point (m). Equirectangular projection per segment — fine
/// at truck-route scale.
({int segIndex, LatLng snapped, double offRouteM, double traveledM})
    projectOnRoute(List<LatLng> route, LatLng pos) {
  assert(route.length >= 2);
  var bestSeg = 0;
  var bestSnap = route.first;
  var bestDist = double.infinity;
  var bestTraveled = 0.0;
  var cumul = 0.0;
  for (var i = 0; i < route.length - 1; i++) {
    final a = route[i], b = route[i + 1];
    final t = _projT(a, b, pos);
    final snap = LatLng(
      a.latitude + (b.latitude - a.latitude) * t,
      a.longitude + (b.longitude - a.longitude) * t,
    );
    final dist = _d.as(LengthUnit.Meter, pos, snap);
    if (dist < bestDist) {
      bestDist = dist;
      bestSeg = i;
      bestSnap = snap;
      bestTraveled = cumul + _d.as(LengthUnit.Meter, a, snap);
    }
    cumul += _d.as(LengthUnit.Meter, a, b);
  }
  return (
    segIndex: bestSeg,
    snapped: bestSnap,
    offRouteM: bestDist,
    traveledM: bestTraveled
  );
}

double _projT(LatLng a, LatLng b, LatLng p) {
  final ax = a.longitude, ay = a.latitude;
  final dx = b.longitude - ax, dy = b.latitude - ay;
  final len2 = dx * dx + dy * dy;
  if (len2 == 0) return 0;
  final t = ((p.longitude - ax) * dx + (p.latitude - ay) * dy) / len2;
  return t.clamp(0.0, 1.0);
}

/// Metres-from-route-start of each step's maneuver point (monotone,
/// clamped). Precompute once per fetched route.
List<double> stepStartOffsets(List<LatLng> route, List<NavStep> steps) {
  final out = <double>[];
  var last = 0.0;
  for (final s in steps) {
    final p = projectOnRoute(route, s.location);
    last = p.traveledM < last ? last : p.traveledM;
    out.add(last);
  }
  return out;
}

/// The step whose maneuver the driver is approaching: the first step whose
/// start offset is still ahead of [traveledM] (with 25m of slack so the
/// banner flips right as the truck passes the maneuver).
int currentStepIndex(List<double> stepStartM, double traveledM) {
  for (var i = 0; i < stepStartM.length; i++) {
    if (stepStartM[i] > traveledM + 25) return i;
  }
  return stepStartM.isEmpty ? 0 : stepStartM.length - 1;
}

double remainingMeters(double totalM, double traveledM) =>
    (totalM - traveledM).clamp(0.0, double.infinity);

bool isOffRoute(double offRouteM) => offRouteM > 50;

bool hasArrived(LatLng pos, LatLng dest) =>
    _d.as(LengthUnit.Meter, pos, dest) < 150;

// ---- Road-test hardening (2026-12-14) ---------------------------------------
//
// Everything below exists because of the pre-road-test review: on a straight
// emulator drive none of it matters, on a real road all of it does.

/// Metres between two points by haversine — cheap, and exact enough at the
/// scale of one route segment. `Distance()` above is Vincenty, iterative, and
/// rounds to whole metres; calling it three times per segment per GPS fix over
/// a long-haul polyline is what froze the UI.
double fastMeters(LatLng a, LatLng b) {
  const r = 6371008.8;
  final dLat = (b.latitude - a.latitude) * math.pi / 180;
  final dLng = (b.longitude - a.longitude) * math.pi / 180;
  final la1 = a.latitude * math.pi / 180, la2 = b.latitude * math.pi / 180;
  final h = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(la1) * math.cos(la2) * math.sin(dLng / 2) * math.sin(dLng / 2);
  return 2 * r * math.asin(math.min(1.0, math.sqrt(h)));
}

/// Follows the truck along ONE route, fix after fix.
///
/// [projectOnRoute] scans the whole polyline and takes the nearest segment.
/// Two faults follow on a real road:
///
/// * **Cost.** A long haul is tens of thousands of points; a full scan on
///   every fix (and once per step when a route lands) is millions of distance
///   calls on the UI isolate.
/// * **Doubling back.** Where the route leaves a mine by the road it came in
///   on, the nearest segment can be the OTHER pass. Progress then jumps back
///   to the outbound lane, and the step, the voice and the ETA follow it.
///
/// The tracker remembers where the truck was and searches a window around it,
/// biased forward. Only when nothing in the window is close does it fall back
/// to a full scan (a cold start, or a truck that rejoined far down the road).
class RouteTracker {
  RouteTracker(this.points)
      : assert(points.length >= 2),
        cumulM = _cumulative(points);

  final List<LatLng> points;

  /// `cumulM[i]` = metres from the start to `points[i]`.
  final List<double> cumulM;

  double get lengthM => cumulM.last;

  int? _seg;
  double _traveled = 0;

  static const _behind = 15;
  static const _ahead = 400;

  /// Beyond this from the windowed best, the window is not trusted.
  static const _lostM = 150.0;

  static List<double> _cumulative(List<LatLng> pts) {
    final out = List<double>.filled(pts.length, 0);
    for (var i = 1; i < pts.length; i++) {
      out[i] = out[i - 1] + fastMeters(pts[i - 1], pts[i]);
    }
    return out;
  }

  ({int segIndex, LatLng snapped, double offRouteM, double traveledM})
      _search(LatLng pos, int from, int to, {double? sinceM}) {
    var bestSeg = from;
    var bestSnap = points[from];
    var bestDist = double.infinity;
    var bestScore = double.infinity;
    for (var i = from; i < to; i++) {
      final a = points[i], b = points[i + 1];
      final t = _projT(a, b, pos);
      final snap = LatLng(
        a.latitude + (b.latitude - a.latitude) * t,
        a.longitude + (b.longitude - a.longitude) * t,
      );
      final dist = fastMeters(pos, snap);
      // Forward bias: a candidate BEHIND the truck's last progress costs half
      // a metre per metre of going backwards (beyond 30 m of slack). On an
      // out-and-back road the other pass is metres away; this keeps progress
      // on the pass being driven. A real U-turn is off-route anyway and
      // reroutes.
      var score = dist;
      if (sinceM != null) {
        final back = sinceM - 30 - (cumulM[i] + fastMeters(a, snap));
        if (back > 0) score += back * 0.5;
      }
      if (score < bestScore) {
        bestScore = score;
        bestDist = dist;
        bestSeg = i;
        bestSnap = snap;
      }
    }
    return (
      segIndex: bestSeg,
      snapped: bestSnap,
      offRouteM: bestDist,
      traveledM: cumulM[bestSeg] + fastMeters(points[bestSeg], bestSnap),
    );
  }

  ({int segIndex, LatLng snapped, double offRouteM, double traveledM}) project(
      LatLng pos) {
    final last = points.length - 1;
    final seg = _seg;
    var r = seg == null
        ? _search(pos, 0, last)
        : _search(
            pos,
            math.max(0, seg - _behind),
            math.min(last, seg + _ahead),
            sinceM: _traveled,
          );
    if (seg != null && r.offRouteM > _lostM) {
      final global = _search(pos, 0, last);
      if (global.offRouteM < r.offRouteM) r = global;
    }
    _seg = r.segIndex;
    _traveled = r.traveledM;
    return r;
  }

  /// Metres-from-start of each step's manoeuvre, searched in order so the
  /// whole route is walked once — not once per step.
  List<double> stepOffsets(List<NavStep> steps) {
    final out = <double>[];
    var from = 0;
    var lastM = 0.0;
    final end = points.length - 1;
    for (final s in steps) {
      var r = _search(s.location, from, math.min(end, from + 2000));
      if (r.offRouteM > 50) r = _search(s.location, from, end);
      from = r.segIndex;
      lastM = math.max(lastM, r.traveledM);
      out.add(lastM);
    }
    return out;
  }
}

/// Decides "you have arrived" the way a driver means it.
///
/// The old rule was a bare 150 m straight-line circle, once, forever: a truck
/// passing within 150 m of a pin beside the highway at 90 km/h "arrived", the
/// arrival card covered the HUD, and nothing ever un-arrived it.
///
/// Now: within 40 m on any credible fix, or within 120 m while slow (under
/// 20 km/h) — either held for two fixes in a row, and never on a fix whose
/// error is larger than 60 m. Driving 400 m away again clears it.
class ArrivalDetector {
  static const nearM = 40.0;
  static const slowM = 120.0;
  static const slowKmh = 20.0;
  static const maxAccuracyM = 60.0;
  static const leftM = 400.0;
  static const fixesNeeded = 2;

  bool _arrived = false;
  int _streak = 0;

  bool get arrived => _arrived;

  /// Feed every fix; returns true on the fix that ARRIVES (once).
  bool update({
    required double distanceM,
    double? accuracyM,
    double speedKmh = 0,
  }) {
    if (_arrived) {
      if (distanceM > leftM) {
        _arrived = false;
        _streak = 0;
      }
      return false;
    }
    final credible = accuracyM == null || accuracyM <= maxAccuracyM;
    final qualifies = credible &&
        (distanceM <= nearM || (distanceM <= slowM && speedKmh < slowKmh));
    _streak = qualifies ? _streak + 1 : 0;
    if (_streak >= fixesNeeded) {
      _arrived = true;
      return true;
    }
    return false;
  }

  void reset() {
    _arrived = false;
    _streak = 0;
  }
}

/// Off-route judged against the fix's own error.
///
/// Returns null when the fix is too poor to judge (accuracy over 75 m): in a
/// cutting, under a canopy or with a cold receiver the position wanders by
/// more than the road is wide, and treating that as a wrong turn rerouted and
/// said "Rerouting" every 15 seconds. Otherwise off-route means further than
/// twice the fix error from the line, and never less than 50 m.
bool? isOffRouteFix(double offRouteM, {double? accuracyM}) {
  if (accuracyM != null && accuracyM > 75) return null;
  final acc = accuracyM ?? 0;
  final threshold = math.max(50.0, math.min(150.0, 2 * acc));
  return offRouteM > threshold;
}

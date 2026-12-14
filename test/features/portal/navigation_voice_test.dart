import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/portal/services/navigation_voice.dart';

void main() {
  test('announces each gate once, in order, and never when muted', () {
    final spoken = <String>[];
    final v = NavVoice(speak: (t) async => spoken.add(t));

    // Approach: 1200 → 980 → 800 → 250 → 40 metres.
    for (final m in [1200.0, 980.0, 800.0, 250.0, 40.0]) {
      v.onProgress(
          stepIndex: 1, metersToManeuver: m, instruction: 'Turn left onto R59');
    }
    expect(spoken, [
      'In 1 kilometre, turn left onto R59',
      'In 250 metres, turn left onto R59',
      'Turn left onto R59',
    ]);

    spoken.clear();
    v.muted = true;
    v.onProgress(stepIndex: 2, metersToManeuver: 100, instruction: 'Turn right');
    expect(spoken, isEmpty);

    v.muted = false;
    v.reset();
    v.onProgress(
        stepIndex: 1, metersToManeuver: 990, instruction: 'Turn left onto R59');
    expect(spoken, ['In 1 kilometre, turn left onto R59']); // gates re-armed
  });

  // Road-test review 2026-12-14: the gates spoke FIXED phrases, so a route
  // that landed 700 m before a turn said "In 1 kilometer".
  test('says the distance that is actually left', () {
    final spoken = <String>[];
    final v = NavVoice(speak: (t) async => spoken.add(t));
    v.onProgress(stepIndex: 1, metersToManeuver: 700, instruction: 'Keep left');
    expect(spoken, ['In 700 metres, keep left']);
  });

  test('at highway speed the "now" call comes early enough to act on', () {
    final spoken = <String>[];
    final v = NavVoice(speak: (t) async => spoken.add(t));
    // 100 km/h is 28 m/s: at the old 60 m gate the call came 2 s before the
    // turn. 110 m out must already be "now".
    v.onProgress(
        stepIndex: 3,
        metersToManeuver: 110,
        instruction: 'Take the exit',
        speedKmh: 100);
    expect(spoken.last, 'Take the exit');
  });

  test('two hazards trading places are each announced once', () {
    final spoken = <String>[];
    final v = NavVoice(speak: (t) async => spoken.add(t));
    for (var i = 0; i < 3; i++) {
      v.announceHazard(hazardId: 1, text: 'Caution: pothole ahead');
      v.announceHazard(hazardId: 2, text: 'Caution: blasting zone ahead');
    }
    expect(spoken, ['Caution: pothole ahead', 'Caution: blasting zone ahead']);
  });

  test('rerouting/arrival announcements respect mute', () {
    final spoken = <String>[];
    final v = NavVoice(speak: (t) async => spoken.add(t));
    v.announceRerouting();
    v.announceArrived();
    expect(spoken, ['Rerouting', 'You have arrived at your destination']);
    spoken.clear();
    v.muted = true;
    v.announceRerouting();
    v.announceArrived();
    expect(spoken, isEmpty);
  });

  test('stop() silences anything still queued', () async {
    var stopped = 0;
    final v = NavVoice(speak: (t) async {}, stop: () async => stopped++);
    await v.stop();
    expect(stopped, 1);
  });
}

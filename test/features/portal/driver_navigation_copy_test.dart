// Driver review #12–#14: the navigation banner and HUD's words and tones.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/core/design/tokens/ml_tokens.dart';
import 'package:flutter_application_1/features/portal/screens/driver_navigation_screen.dart';

void main() {
  // #12 — "4.0 km" broke onto two lines between the figure and the unit
  // ("4.0 / km"): a plain space. A no-break space holds them together.
  test('a distance never breaks between its figure and its unit', () {
    for (final m in [40.0, 850.0, 4000.0, 123456.0]) {
      expect(navDistance(m), isNot(contains(' ')),
          reason: '"${navDistance(m)}" can break between figure and unit');
      expect(navDistance(m), contains(' '));
      expect(navInDistance(m), matches(RegExp('^In [0-9.]+ k?m\$')));
    }
    expect(navDistance(4000), '4.0 km');
    expect(navInDistance(240), 'In 240 m');
  });

  // #13 — "then Turn right onto…": a capital in the middle of a sentence.
  test('the "then" line continues the sentence in lower case', () {
    expect(navThenLine('Turn right onto Robin Drive'),
        'then turn right onto Robin Drive');
    expect(navThenLine('Continue onto Kingfisher Drive'),
        'then continue onto Kingfisher Drive');
    // A code or acronym is a name, not a capitalised word: kept.
    expect(navThenLine('R21 towards Pretoria'), 'then R21 towards Pretoria');
    expect(navThenLine('N4'), 'then N4');
  });

  // #14 — running late is a warning, not an error: nothing has failed.
  test('a late ETA is toned warn, an early or on-time one done', () {
    expect(navPlanTone(5), MlTone.warn);
    expect(navPlanTone(2), MlTone.warn);
    expect(navPlanTone(1), MlTone.done);
    expect(navPlanTone(-4), MlTone.done);
  });

  // Keeps `material.dart` honest as a dependency of the tone test above.
  test('tones resolve in both themes', () {
    for (final b in Brightness.values) {
      expect(navPlanTone(5).colors(b).fg, isNot(MlTone.error.colors(b).fg));
    }
  });
}

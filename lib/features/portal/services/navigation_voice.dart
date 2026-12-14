import 'package:flutter_tts/flutter_tts.dart';

import 'package:flutter_application_1/core/utils/logger.dart';

/// Spoken turn-by-turn guidance (spec 2026-07-16 §4). Distance gates per
/// step: far (≤1000 m), near (≤300 m), now (≤60 m) — each spoken at most
/// once per step; a reroute resets the gates.
class NavVoice {
  static final _log = LoggerFactory.getLogger('NavVoice');

  final Future<void> Function(String text) _speak;
  final Future<void> Function() _stop;
  bool muted = false;

  // Gate memory: stepIndex -> highest gate already announced
  // (0 none, 1 far, 2 near, 3 now).
  final _announced = <int, int>{};

  NavVoice({
    Future<void> Function(String text)? speak,
    Future<void> Function()? stop,
  })  : _speak = speak ?? _defaultSpeak,
        _stop = stop ?? _defaultStop;

  static Future<void> _defaultStop() async {
    try {
      await _tts?.stop();
    } catch (e) {
      _log.w('TTS stop failed: $e');
    }
  }

  /// Silence now. Called when the driver leaves navigation: speech used to
  /// carry on after the screen had gone.
  Future<void> stop() => _stop();

  static FlutterTts? _tts;
  static Future<void> _defaultSpeak(String text) async {
    try {
      final tts = _tts ??= await _init();
      await tts.speak(text);
    } catch (e) {
      _log.w('TTS unavailable: $e'); // voice is best-effort, never fatal
    }
  }

  static Future<FlutterTts> _init() async {
    final tts = FlutterTts();
    try {
      await tts.setLanguage('en-ZA');
    } catch (_) {
      await tts.setLanguage('en-US');
    }
    await tts.setSpeechRate(0.5);
    // QUEUE, not flush: under flush a hazard line spoken a moment after the
    // one-shot "now" turn call cut that call off, and it is never repeated.
    try {
      await tts.setQueueMode(1);
    } catch (_) {
      // Not every platform has queue modes; flush is the fallback.
    }
    return tts;
  }

  void onProgress({
    required int stepIndex,
    required double metersToManeuver,
    required String instruction,
    double speedKmh = 0,
  }) {
    if (muted) return;
    // "Now" means about five seconds before the turn, never under 60 m and
    // never over 150 m: at 100 km/h the old flat 60 m left two seconds.
    final nowM = (speedKmh / 3.6 * 5).clamp(60.0, 150.0);
    // At highway speed the "near" call comes earlier too.
    final nearM = speedKmh >= 70 ? 500.0 : 300.0;
    final gate = metersToManeuver <= nowM
        ? 3
        : metersToManeuver <= nearM
            ? 2
            : metersToManeuver <= 1000
                ? 1
                : 0;
    if (gate == 0) return;
    final already = _announced[stepIndex] ?? 0;
    if (gate <= already) return;
    _announced[stepIndex] = gate;
    // The distance actually left, said the South African way. The gates used
    // to speak fixed phrases, so a route landing 700 m before a turn said
    // "In 1 kilometer".
    final text = gate == 3
        ? instruction
        : 'In ${spokenDistance(metersToManeuver)}, ${_lc(instruction)}';
    _speak(text);
  }

  void announceRerouting() {
    if (!muted) _speak('Rerouting');
  }

  // Hazard proximity announcements (phase-5 T7). Spoken through the same
  // best-effort TTS pipeline as turn instructions, so interrupt/queue
  // behaviour is identical to turn coaching (a newer utterance replaces a
  // stale one — never a competing second voice).
  final _hazardSaidAt = <int, DateTime>{};
  static const _hazardQuiet = Duration(minutes: 10);

  /// Announce an approaching hazard, e.g. "Caution: blasting zone ahead".
  /// Each hazard is said once per ten minutes. It used to de-dupe only the
  /// LAST id, so two hazards trading places as "nearest" alternated forever.
  void announceHazard({required int hazardId, required String text}) {
    if (muted) return;
    final now = DateTime.now();
    final at = _hazardSaidAt[hazardId];
    if (at != null && now.difference(at) < _hazardQuiet) return;
    _hazardSaidAt[hazardId] = now;
    _speak(text);
  }

  void announceArrived() {
    if (!muted) _speak('You have arrived at your destination');
  }

  /// New route fetched — re-arm all gates.
  void reset() => _announced.clear();

  static String _lc(String s) =>
      s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);
}

/// `1 kilometre`, `2.5 kilometres`, `700 metres` — rounded the way a person
/// says it: to 100 m above 300 m, to 50 m below.
String spokenDistance(double m) {
  if (m >= 950) {
    final km = (m / 500).round() / 2;
    final txt = km == km.roundToDouble() ? km.toInt().toString() : '$km';
    return km == 1 ? '1 kilometre' : '$txt kilometres';
  }
  final step = m > 300 ? 100 : 50;
  final r = ((m / step).round() * step).clamp(step, 900);
  return '$r metres';
}

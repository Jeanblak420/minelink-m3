// ============================================================================
// MineLink Technologies — Chart primitives
// ----------------------------------------------------------------------------
// Every chart the two screens use, as CustomPainters. No charting package:
// these are ~500 lines of Canvas work against a Flutter SDK that already has
// everything needed, and adding fl_chart or syncfusion for six shapes would
// cost more than it saves.
//
//   MlSparkline      tiny gradient-filled trend        (dashboard org cards)
//   MlAreaTrend      smoothed area with end dot        (rail "monthly movement")
//   MlFlagshipTrend  current + prior + target, crosshair tooltip
//   MlDonut          segmented ring with a centre slot
//   MlRidge          15-day tempo bars                 (transporter cards)
//   MlMeter          thin progress bar                 (utilisation / seats)
// ============================================================================

import 'package:flutter_application_1/core/design/tokens/m3/ml_shape.dart';
import 'package:intl/intl.dart';
import 'package:flutter_application_1/core/design/tokens/m3/ml_typography.dart';
import 'package:flutter_application_1/core/time/ml_time.dart';
import 'dart:math' as math;
import 'dart:ui' show PathMetric;
import 'package:flutter/material.dart';

import 'minelink_screens_core.dart';
import 'package:flutter_application_1/core/design/tokens/ml_surface_tokens.dart';
import 'package:flutter_application_1/core/design/tokens/ml_tokens.dart';

// ---------------------------------------------------------------------------
// Shared path building
// ---------------------------------------------------------------------------

/// Builds a horizontally-smoothed path through [points] using midpoint cubic
/// control handles — the same curve shape the JS used, so the ported charts
/// read identically.
Path mlSmoothPath(List<Offset> points) {
  final path = Path();
  if (points.isEmpty) return path;
  path.moveTo(points.first.dx, points.first.dy);
  for (var i = 1; i < points.length; i++) {
    final p0 = points[i - 1];
    final p1 = points[i];
    final cx = (p0.dx + p1.dx) / 2;
    path.cubicTo(cx, p0.dy, cx, p1.dy, p1.dx, p1.dy);
  }
  return path;
}

/// Dashes a path. Flutter has no native dash support, so this walks the path
/// metrics and extracts alternating segments.
Path mlDashPath(Path source, {double dash = 6, double gap = 6}) {
  final out = Path();
  for (final PathMetric metric in source.computeMetrics()) {
    double pos = 0;
    while (pos < metric.length) {
      final next = math.min(pos + dash, metric.length);
      out.addPath(metric.extractPath(pos, next), Offset.zero);
      pos = next + gap;
    }
  }
  return out;
}

List<Offset> _project(
  List<double> values,
  Size size, {
  double topPad = 4,
  double bottomPad = 2,
  double? forcedMin,
  double? forcedMax,
}) {
  if (values.isEmpty) return const [];
  final min = forcedMin ?? values.reduce(math.min);
  final max = forcedMax ?? values.reduce(math.max);
  final range = (max - min) == 0 ? 1.0 : (max - min);
  final usable = size.height - topPad - bottomPad;
  return List<Offset>.generate(values.length, (i) {
    final x = values.length == 1
        ? size.width / 2
        : (i / (values.length - 1)) * size.width;
    final y = size.height - bottomPad - ((values[i] - min) / range) * usable;
    return Offset(x, y);
  });
}

// ---------------------------------------------------------------------------
// Sparkline
// ---------------------------------------------------------------------------

class MlAreaTrend extends StatelessWidget {
  const MlAreaTrend({
    super.key,
    required this.data,
    required this.tokens,
    this.height = 68,
  });

  final List<double> data;
  final MlGlass tokens;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _AreaTrendPainter(data, tokens)),
    );
  }
}

class _AreaTrendPainter extends CustomPainter {
  const _AreaTrendPainter(this.data, this.t);

  final List<double> data;
  final MlGlass t;

  @override
  void paint(Canvas canvas, Size size) {
    if (data.length < 2) return;
    final pts = _project(data, size, topPad: 8, bottomPad: 6);
    final line = mlSmoothPath(pts);

    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [t.accent.withValues(alpha: 0.35), t.accent.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );

    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = LinearGradient(
          colors: [t.accent3, t.accent],
        ).createShader(Offset.zero & size),
    );

    // End marker: filled ring in the panel colour so the line reads through it
    final end = pts.last;
    canvas.drawCircle(end, 4, Paint()..color = t.panel);
    canvas.drawCircle(
      end,
      4,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = t.accent,
    );
  }

  @override
  bool shouldRepaint(covariant _AreaTrendPainter old) => old.data != data;
}

// ---------------------------------------------------------------------------
// Flagship trend — current period, prior month, target, crosshair tooltip
// ---------------------------------------------------------------------------

class MlFlagshipTrend extends StatefulWidget {
  const MlFlagshipTrend({
    super.key,
    required this.current,
    required this.previous,
    required this.tokens,
    // DEVIATION from the drop (2026-08-08): target was a non-null 1352 with a
    // hardcoded 'Target 28.0k' caption — the line and the label did not even
    // agree, and neither came from anywhere. Now null means NO TARGET SET, and
    // nothing is drawn: no line, no caption. A target nobody chose that renders
    // identically to one somebody did is exactly what produced the 28,000 t
    // month. Fed from `monthly_targets` via MineLinkTransportersScreen.
    this.target,
    this.targetLabel,
    this.latestLabel = '',
    this.priorLabel,
    this.height = 150,
    this.xLabels = const {0: '01', 4: '05', 8: '09', 12: '13', 16: '17'},
    this.unitCaption = 'Daily · Tons',
    this.monthLabel,
  });

  final List<double> current;
  final List<double> previous;
  final MlGlass tokens;
  /// Tons targeted for the period, or null when none is set.
  final double? target;

  /// Caption for the target line. Derived from [target] when omitted.
  final String? targetLabel;
  final String latestLabel;
  /// Legend label for the prior series. Defaults to the **previous calendar
  /// month** in South African time.
  ///
  /// It defaulted to the literal `'Jul 2026'`. All three portal dashboards
  /// pass their own, so that default was only ever one new call site away
  /// from shipping a year-stale legend.
  final String? priorLabel;
  final double height;
  final Map<int, String> xLabels;
  final String unitCaption;
  /// Month shown in the crosshair tooltip (`AUG 03`). Defaults to the
  /// **current** month in South African time.
  ///
  /// It defaulted to the literal `'Aug'`, and **not one of the three call
  /// sites passes it** — so every flagship chart in the portal told every
  /// buyer, mine and transporter that each point was in August, whatever the
  /// date. It reads correctly for one month a year, which is exactly why it
  /// survived: it was written in August and looked right.
  final String? monthLabel;

  @override
  State<MlFlagshipTrend> createState() => _MlFlagshipTrendState();
}

class _MlFlagshipTrendState extends State<MlFlagshipTrend> {
  int? _hoverIndex;

  /// SAST, per CLAUDE.md §7.1 — these name a business month, and the device's
  /// zone is not the product's.
  String get _monthLabel =>
      widget.monthLabel ?? DateFormat('MMM').format(MlTime.now());

  String get _priorLabel {
    if (widget.priorLabel != null) return widget.priorLabel!;
    final now = MlTime.now();
    // Day 1 of this month, minus a day, lands in the previous month whatever
    // its length — no 30/31 arithmetic to get wrong in February.
    final prior = DateTime(now.year, now.month, 1)
        .subtract(const Duration(days: 1));
    return DateFormat('MMM y').format(prior);
  }

  double _min = 0;
  double _max = 1;

  void _computeBounds() {
    final all = <double>[
      ...widget.current,
      ...widget.previous,
      // Only widens the scale when there is a target; an absent one must not
      // drag the bounds toward zero.
      if (widget.target != null) widget.target!,
    ];
    _min = all.reduce(math.min) - 80;
    _max = all.reduce(math.max) + 95;
  }

  void _updateHover(Offset local, double width) {
    if (widget.current.length < 2) return;
    final frac = (local.dx / width).clamp(0.0, 1.0);
    final i = (frac * (widget.current.length - 1)).round();
    if (i != _hoverIndex) setState(() => _hoverIndex = i);
  }

  @override
  Widget build(BuildContext context) {
    _computeBounds();
    final t = widget.tokens;
    final n = widget.current.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final size = Size(c.maxWidth, widget.height);
            final pts = _project(widget.current, size,
                topPad: 0, bottomPad: 0, forcedMin: _min, forcedMax: _max);

            return MouseRegion(
              onHover: (e) => _updateHover(e.localPosition, c.maxWidth),
              onExit: (_) => setState(() => _hoverIndex = null),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (d) => _updateHover(d.localPosition, c.maxWidth),
                onPanEnd: (_) => setState(() => _hoverIndex = null),
                onTapDown: (d) => _updateHover(d.localPosition, c.maxWidth),
                child: SizedBox(
                  height: widget.height,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _FlagshipPainter(
                            current: widget.current,
                            previous: widget.previous,
                            target: widget.target,
                            min: _min,
                            max: _max,
                            t: t,
                            hoverIndex: _hoverIndex,
                          ),
                        ),
                      ),

                      // Target caption, riding just above its own dashed line.
                      // Absent entirely when no target is set — see the note
                      // on the constructor.
                      //
                      // On its own ground, for the reason written out at the
                      // matching caption in `tons_moved_card.dart`: this text
                      // sits INSIDE the plot body, and the series decides
                      // where it goes. The sibling `_LatestPill` a few lines
                      // down has always had a ground; this one had none, and
                      // the two are the same kind of thing over the same kind
                      // of paint.
                      //
                      // AT THE LEFT END WHEN THE LINE RUNS NEAR THE TOP — the
                      // same rule as the reference's `tons_moved_card.dart`.
                      // The period pill (`7 days`) lives at the top-right
                      // corner, and a target that outruns the data — the
                      // normal case, since a monthly target's daily pace is
                      // set against the busiest day, not the average — puts
                      // the target line in the top tenth of the plot. Right-
                      // anchored, the caption sat under the pill and the mine
                      // dashboard read "TARGET 9▮7 days". Found in the Phase 3
                      // mine-portal pass, 2026-08-23; pinned by
                      // `flagship_trend_caption_test.dart`.
                      if (widget.target != null)
                        Positioned(
                          right: flagshipCaptionAnchorsLeft(
                            _yFor(widget.target!, widget.height),
                            widget.height,
                          )
                              ? null
                              : 6,
                          left: flagshipCaptionAnchorsLeft(
                            _yFor(widget.target!, widget.height),
                            widget.height,
                          )
                              ? 0
                              : null,
                          top: _yFor(widget.target!, widget.height) - 20,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: t.bg0.withValues(alpha: 0.92),
                              border: Border.all(
                                color: t.accent2.withValues(alpha: 0.35),
                              ),
                              borderRadius: MlShape.radiusSmall,
                            ),
                            child: Text(
                              (widget.targetLabel ??
                                      'Target ${mlThousands(widget.target!.round())} t')
                                  .toUpperCase(),
                              style: context.mlText.code(
                                color: t.accent2,
                                size: 9,
                                weight: FontWeight.w500,
                                letterSpacing: 2,
                              ),
                            ),
                          ),
                        ),

                      if (widget.latestLabel.isNotEmpty)
                        Positioned(
                          right: 0,
                          top: -6,
                          child: _LatestPill(
                              label: widget.latestLabel, tokens: t),
                        ),

                      if (_hoverIndex != null && pts.isNotEmpty)
                        _tooltip(pts, c.maxWidth, t),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        _xAxis(t, n),
        const SizedBox(height: 8),
        _footer(t),
      ],
    );
  }

  double _yFor(double v, double h) =>
      h - ((v - _min) / (_max - _min)) * h;

  Widget _tooltip(List<Offset> pts, double width, MlGlass t) {
    final i = _hoverIndex!.clamp(0, pts.length - 1);
    final p = pts[i];
    final frac = p.dx / width;

    final cur = widget.current[i];
    final prev = i < widget.previous.length ? widget.previous[i] : null;

    // Flip the card away from whichever edge it would overrun.
    final alignRight = frac > 0.82;
    final alignLeft = frac < 0.14;

    return Positioned(
      left: alignLeft ? p.dx : null,
      right: alignRight ? width - p.dx : null,
      top: math.max(0, p.dy - 92),
      child: FractionalTranslation(
        translation:
            alignLeft || alignRight ? Offset.zero : const Offset(-0.5, 0),
        child: Container(
          constraints: const BoxConstraints(minWidth: 96),
          padding: const EdgeInsets.fromLTRB(11, 8, 11, 9),
          decoration: BoxDecoration(
            color: t.bg0.withValues(alpha: 0.94),
            border: Border.all(color: t.lineStrong),
            borderRadius: MlShape.radiusMedium,
            boxShadow: [
              BoxShadow(
                color: MlTokens.overlayDark.withValues(alpha: t.isDark ? 0.9 : 0.18),
                blurRadius: 32,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$_monthLabel ${(i + 1).toString().padLeft(2, '0')}'
                    .toUpperCase(),
                style: context.mlText.code(
                  color: t.inkLo,
                  size: 9,
                  weight: FontWeight.w400,
                  letterSpacing: 1.6,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${_fmt(cur)} t',
                style: context.mlText.code(
                  color: t.inkHi,
                  size: 14,
                  weight: FontWeight.w600,
                ),
              ),
              if (prev != null) ...[
                const SizedBox(height: 3),
                Text(
                  '${_priorLabel.split(' ').first} · ${_fmt(prev)} t',
                  style: context.mlText.code(
                    color: t.inkMid,
                    size: 10,
                    weight: FontWeight.w400,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _xAxis(MlGlass t, int n) {
    final style = context.mlText.code(
      color: t.inkLo,
      size: 9,
      weight: FontWeight.w400,
      letterSpacing: 1.4,
    );
    return SizedBox(
      height: 14,
      child: LayoutBuilder(
        builder: (context, c) => Stack(
          children: [
            for (final e in widget.xLabels.entries)
              Positioned(
                left: (e.key / (n - 1)) * c.maxWidth - (e.key == 0 ? 0 : 8),
                child: Text(e.value, style: style),
              ),
            Positioned(
              right: 0,
              child: Text('Today', style: style.copyWith(color: t.inkMid)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _footer(MlGlass t) {
    Widget swatch(Color color, {bool dashed = false}) => Container(
          width: 16,
          height: 2,
          decoration: BoxDecoration(
            color: dashed ? null : color,
            border: dashed
                ? Border(top: BorderSide(color: color, width: 2))
                : null,
          ),
        );

    // `Flexible` on the label, and a bound on the whole key below.
    //
    // A `Wrap` lays its children out against UNBOUNDED main-axis constraints —
    // that is how it discovers their natural widths — so a legend wider than
    // the Wrap's own line does not shrink, it overflows. Measured 2026-08-20 on
    // the buyer dashboard at 360px and text scale 1.3: the "vs previous period"
    // key wanted 192px of a 180px line and ran 12px over. Same family as
    // CLAUDE.md §10.4's Row rule, one container along.
    //
    // `Flexible` alone does nothing here for the same reason; it needs the
    // `ConstrainedBox` below to have something to be flexible within.
    Widget legend(String label, Widget sw) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            sw,
            const SizedBox(width: 7),
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.mlText.labelSmall.copyWith(
                    color: t.inkMid,
                    fontWeight: FontWeight.w400,
                  )),
            ),
          ],
        );

    return Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              Widget bounded(Widget child) => ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: c.maxWidth),
                    child: child,
                  );
              return Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  // The key names the series the way the pill does ("7
                  // days"), not a generic "This period" beside a "Previous
                  // 7 days" that IS specific.
                  bounded(legend(
                      widget.latestLabel.isNotEmpty
                          ? widget.latestLabel
                          : 'This period',
                      swatch(t.accent))),
                  bounded(legend(_priorLabel,
                      swatch(t.inkMid.withValues(alpha: 0.7), dashed: true))),
                  // NO KEY FOR A LINE THAT IS NOT DRAWN. The painter and the
                  // caption already guard on `target != null`; the legend
                  // did not, so every dashboard with no target set carried a
                  // "Target" key for nothing — a target nobody chose,
                  // rendering as a thing (CLAUDE.md §4, the 28,000 t rule;
                  // design-reference §5.7). Found by two reviewers,
                  // 2026-08-23.
                  if (widget.target != null)
                    bounded(legend('Target',
                        swatch(t.accent2.withValues(alpha: 0.6),
                            dashed: true))),
                ],
              );
            },
          ),
        ),
        Text(
          widget.unitCaption.toUpperCase(),
          style: context.mlText.code(
            color: t.inkXlo,
            size: 9,
            weight: FontWeight.w400,
            letterSpacing: 1.8,
          ),
        ),
      ],
    );
  }

  static String _fmt(double v) {
    final s = v.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}

/// Whether the flagship chart's target caption sits at the LEFT end of its
/// line rather than the right.
///
/// [lineY] is the target line's y inside a plot [height] tall, measured from
/// the top. The top-right corner belongs to the period pill, so a line in the
/// top 30% of the plot — where a daily-pace target normally runs — sends the
/// caption to the left end, as `tons_moved_card.dart` already does. Public so
/// a test can ask it directly.
bool flagshipCaptionAnchorsLeft(double lineY, double height) =>
    height > 0 && lineY / height < 0.3;

class _LatestPill extends StatelessWidget {
  const _LatestPill({required this.label, required this.tokens});

  final String label;
  final MlGlass tokens;

  @override
  Widget build(BuildContext context) {
    final t = tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: t.bg0.withValues(alpha: 0.92),
        border: Border.all(color: t.accent.withValues(alpha: 0.4)),
        borderRadius: MlShape.radiusSmall,
        boxShadow: [
          BoxShadow(
            color: t.accent.withValues(alpha: 0.10),
            blurRadius: 0,
            spreadRadius: 3,
          ),
          BoxShadow(
            color: MlTokens.overlayDark.withValues(alpha: t.isDark ? 0.85 : 0.15),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Text(
        label,
        style: context.mlText.code(
          color: t.inkHi,
          size: 12,
          weight: FontWeight.w600,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class _FlagshipPainter extends CustomPainter {
  const _FlagshipPainter({
    required this.current,
    required this.previous,
    required this.target,
    required this.min,
    required this.max,
    required this.t,
    required this.hoverIndex,
  });

  final List<double> current;
  final List<double> previous;
  final double? target;
  final double min;
  final double max;
  final MlGlass t;
  final int? hoverIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (current.length < 2) return;

    final curPts = _project(current, size,
        topPad: 0, bottomPad: 0, forcedMin: min, forcedMax: max);
    final prevPts = _project(previous, size,
        topPad: 0, bottomPad: 0, forcedMin: min, forcedMax: max);

    // Faint horizontal guides at thirds
    final guide = Paint()
      ..color = t.isDark
          ? MlTokens.overlayLight.withValues(alpha: 0.03)
          : MlTokens.overlayDark.withValues(alpha: 0.04)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, size.height * 0.33),
        Offset(size.width, size.height * 0.33), guide);
    canvas.drawLine(Offset(0, size.height * 0.66),
        Offset(size.width, size.height * 0.66), guide);

    final curPath = mlSmoothPath(curPts);

    // Area under the current series
    final area = Path.from(curPath)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            t.accent.withValues(alpha: 0.32),
            t.accent.withValues(alpha: 0.08),
            t.accent.withValues(alpha: 0),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(Offset.zero & size),
    );

    // Target line — drawn only when there is one.
    if (target != null) {
      final ty = size.height - ((target! - min) / (max - min)) * size.height;
      canvas.drawPath(
        mlDashPath(
          Path()
            ..moveTo(0, ty)
            ..lineTo(size.width, ty),
          dash: 7,
          gap: 8,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = t.accent2.withValues(alpha: 0.45),
      );
    }

    // Prior month
    canvas.drawPath(
      mlDashPath(mlSmoothPath(prevPts), dash: 3, gap: 6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..color = t.inkMid.withValues(alpha: 0.55),
    );

    // Current series
    canvas.drawPath(
      curPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = LinearGradient(
          colors: [t.accent3, t.accent],
        ).createShader(Offset.zero & size),
    );

    // Every third point, plus the last
    for (var i = 0; i < curPts.length; i++) {
      final isEnd = i == curPts.length - 1;
      if (!isEnd && i % 3 != 0) continue;
      final p = curPts[i];
      if (isEnd) {
        canvas.drawCircle(
            p, 10, Paint()..color = t.accent.withValues(alpha: 0.16));
        canvas.drawCircle(p, 3.5, Paint()..color = t.accent);
      } else {
        canvas.drawCircle(p, 3.5, Paint()..color = t.panel);
        canvas.drawCircle(
          p,
          3.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = t.accent,
        );
      }
    }

    // Crosshair
    if (hoverIndex != null) {
      final i = hoverIndex!.clamp(0, curPts.length - 1);
      final p = curPts[i];
      canvas.drawLine(
        Offset(p.dx, 0),
        Offset(p.dx, size.height),
        Paint()
          ..strokeWidth = 1
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              t.accent2.withValues(alpha: 0),
              t.accent2.withValues(alpha: 0.55),
              t.accent2.withValues(alpha: 0.55),
              t.accent2.withValues(alpha: 0),
            ],
            stops: const [0, 0.3, 0.7, 1],
          ).createShader(
              Rect.fromLTWH(p.dx - 1, 0, 2, size.height)),
      );
      canvas.drawCircle(p, 4.5, Paint()..color = t.accent);
      canvas.drawCircle(
        p,
        4.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = t.inkHi.withValues(alpha: 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FlagshipPainter old) =>
      old.hoverIndex != hoverIndex ||
      old.current != current ||
      old.t.isDark != t.isDark;
}

// ---------------------------------------------------------------------------
// Donut
// ---------------------------------------------------------------------------

class MlDonut extends StatelessWidget {
  const MlDonut({
    super.key,
    required this.segments,
    required this.trackColor,
    this.size = 160,
    this.thickness = 18,
    this.centre,
    this.legend = false,
  });

  final List<MlDonutSegment> segments;
  final Color trackColor;
  final double size;
  final double thickness;
  final Widget? centre;

  /// Names every segment beside the ring — a colour dot, the label and its
  /// value — as the reference does (docs/design-reference.md, "Donut").
  /// Without it a multi-hue ring says nothing about which colour is which;
  /// that was the portal dashboards until 2026-12-14 (transporter review #3).
  ///
  /// Beside the ring when there is room, under it when there is not. Under a
  /// bounded height the ring is the part that gives way (scaled down), never
  /// the legend: the legend is what makes the ring readable.
  final bool legend;

  static const double _legendMinWidth = 140;
  static const double _gap = 24;

  Widget _ring() {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _DonutPainter(segments, thickness, trackColor),
          ),
          if (centre != null) centre!,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!legend) return _ring();
    return LayoutBuilder(
      builder: (context, c) {
        final list = _DonutLegend(segments: segments);
        if (c.maxWidth >= size + _gap + _legendMinWidth) {
          // The ring keeps its full size — the branch is only taken when it
          // and a usable legend both fit — and the legend takes what is left,
          // capped so a wide card does not push the values far from their
          // names. Scaling the ring here instead shrank it to ~95px on a phone
          // and made its centre figure unreadable (measured 2026-12-14).
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(fit: BoxFit.scaleDown, child: _ring()),
              const SizedBox(width: _gap),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 220),
                  child: list,
                ),
              ),
            ],
          );
        }
        if (!c.hasBoundedHeight) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [_ring(), const SizedBox(height: 16), list],
          );
        }
        return Column(
          children: [
            Expanded(
              child: FittedBox(fit: BoxFit.scaleDown, child: _ring()),
            ),
            const SizedBox(height: 12),
            list,
          ],
        );
      },
    );
  }
}

class _DonutLegend extends StatelessWidget {
  const _DonutLegend({required this.segments});

  final List<MlDonutSegment> segments;

  static String _value(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final s = MlSemantic.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < segments.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: segments[i].color,
                  borderRadius: MlShape.radiusExtraSmall,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  segments[i].label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.mlText.bodySmall.copyWith(color: s.textBody),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                segments[i].valueLabel ?? _value(segments[i].value),
                style: context.mlText.code(color: s.textStrong, size: 12),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter(this.segments, this.thickness, this.trackColor);

  final List<MlDonutSegment> segments;
  final double thickness;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final total = segments.fold<double>(0, (a, s) => a + s.value);
    if (total <= 0) return;

    final r = (size.width - thickness) / 2;
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: r,
    );

    canvas.drawCircle(
      rect.center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness
        ..color = trackColor,
    );

    var start = -math.pi / 2;
    for (final s in segments) {
      final sweep = (s.value / total) * math.pi * 2;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = thickness
          ..strokeCap = StrokeCap.butt
          ..color = s.color,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.segments != segments || old.trackColor != trackColor;
}

// ---------------------------------------------------------------------------
// Ridge — the 15-day tempo bars on transporter cards
// ---------------------------------------------------------------------------

class MlRidge extends StatelessWidget {
  const MlRidge({
    super.key,
    required this.data,
    required this.color,
    this.height = 32,
  });

  final List<double> data;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    // A company with no tonnage in the window makes every bar 0, and 0/0 is
    // NaN — which a Container height turns into a layout assertion. Fall back
    // to 1 so an idle transporter renders a flat floor instead of crashing.
    final peak = data.isEmpty ? 0.0 : data.reduce(math.max);
    final max = peak > 0 ? peak : 1.0;
    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < data.length; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            Expanded(
              child: Container(
                constraints: const BoxConstraints(minWidth: 3),
                height: math.max(3, (data[i] / max) * height),
                decoration: BoxDecoration(
                  borderRadius: MlShape.radiusExtraSmall,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [color, color.withValues(alpha: 0.3)],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Meter — utilisation / on-time / seat bars
// ---------------------------------------------------------------------------

class MlMeter extends StatelessWidget {
  const MlMeter({
    super.key,
    required this.value,
    required this.track,
    required this.fill,
    this.height = 4,
    this.radius = 2,
    this.gradientEnd,
  });

  /// 0–1.
  final double value;
  final Color track;
  final Color fill;
  final Color? gradientEnd;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        height: height,
        color: track,
        child: FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: value.clamp(0.0, 1.0),
          // A no-op here — the `Container(height:)` above already hands down a
          // tight height — and stated anyway, because the two meters that did
          // NOT state it were both invisible. See the guard
          // `fractional-fill-declares-its-height`.
          heightFactor: 1,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              gradient: gradientEnd == null
                  ? null
                  : LinearGradient(colors: [fill, gradientEnd!]),
              color: gradientEnd == null ? fill : null,
            ),
          ),
        ),
      ),
    );
  }
}

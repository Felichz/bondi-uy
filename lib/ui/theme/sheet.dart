// Surface material: opaque sheets with a subtle gradient.
//
// No transparency: the text reads with the contrast of a sheet of paper over
// any part of the map. The depth comes from a barely noticeable gradient
// (brighter at the top), an edge that catches the light at the top and settles
// at the bottom, and a long, clean shadow that leaves no gray band.

import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_theme.dart';
import 'look.dart';
import 'glyphs.dart';

/// Flat sheets, with no gradient or edge (high contrast, pixel tests).
final sheetSolidProvider = Provider<bool>((_) => false);

class Sheet extends ConsumerWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius radio;

  /// Stronger shadow for main floating panels.
  final bool elevated;

  /// No shadow (full screens).
  final bool withShadow;

  const Sheet({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radio = const BorderRadius.all(Radius.circular(24)),
    this.elevated = true,
    this.withShadow = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = BondiColors.of(context);
    final look = BondiLook.of(context);
    final flat =
        ref.watch(sheetSolidProvider) || MediaQuery.highContrastOf(context);
    if (look.printed) {
      return _Ticket(
        radius: look.corners(radio),
        padding: padding,
        elevated: elevated,
        withShadow: withShadow,
        flat: flat,
        colors: c,
        child: child,
      );
    }
    final content = ClipRRect(
      borderRadius: radio,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: flat ? c.sheetSolid : null,
          gradient:
              flat
                  ? null
                  : LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [c.sheetAbove, c.sheetBelow],
                  ),
        ),
        child: CustomPaint(
          foregroundPainter:
              flat
                  ? null
                  : _Edge(
                    radio: radio,
                    light: c.borderLight,
                    shadow: c.borderShadow,
                  ),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
    if (!withShadow) return content;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radio,
        boxShadow: [
          // Long and diffuse, drawn inward: it floats without smudging.
          BoxShadow(
            color: c.shadow,
            blurRadius: elevated ? 48 : 24,
            offset: Offset(0, elevated ? 20 : 8),
            spreadRadius: elevated ? -18 : -10,
          ),
          // Contact shadow: defines the edge against the map.
          BoxShadow(
            color: c.shadowNear,
            blurRadius: elevated ? 8 : 4,
            offset: const Offset(0, 2),
            spreadRadius: -2,
          ),
        ],
      ),
      child: content,
    );
  }
}

class _Edge extends CustomPainter {
  final BorderRadius radio;
  final Color light;
  final Color shadow;
  const _Edge({required this.radio, required this.light, required this.shadow});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(
      radio.toRRect(rect).deflate(0.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light, shadow],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_Edge o) =>
      o.radio != radio || o.light != light || o.shadow != shadow;
}

// --- Boleto: the sheet is a paper ticket -----------------------------------
//
// Cream paper with a fine grain, a rule printed 5 px inside the edge, and a
// short shadow (paper resting on the map, not floating above it). A
// [Perforation] inside cuts the ticket: a dashed line and two half-round
// notches in its edges, like the stub of a bus ticket.

/// Half-round notches of a ticket, and how far inside the rule goes.
const _notch = 8.0, _ruleInset = 5.0;

class _Ticket extends StatefulWidget {
  final BorderRadius radius;
  final EdgeInsetsGeometry padding;
  final bool elevated, withShadow, flat;
  final BondiColors colors;
  final Widget child;
  const _Ticket({
    required this.radius,
    required this.padding,
    required this.elevated,
    required this.withShadow,
    required this.flat,
    required this.colors,
    required this.child,
  });

  @override
  State<_Ticket> createState() => _TicketState();
}

class _TicketState extends State<_Ticket> {
  /// Where the perforations are, from the top of the ticket.
  final _notches = ValueNotifier<List<double>>(const []);
  final _box = GlobalKey();

  @override
  void dispose() {
    _notches.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.colors;
    return _TicketScope(
      state: this,
      child: ValueListenableBuilder<List<double>>(
        valueListenable: _notches,
        builder:
            (context, notches, child) => CustomPaint(
              painter:
                  widget.withShadow
                      ? _TicketShadow(
                        widget.radius,
                        notches,
                        c,
                        elevated: widget.elevated,
                      )
                      : null,
              child: ClipPath(
                clipper: _TicketClip(widget.radius, notches),
                child: CustomPaint(
                  painter: _Paper(c, flat: widget.flat),
                  foregroundPainter: _Rule(widget.radius, notches, c),
                  child: child,
                ),
              ),
            ),
        child: KeyedSubtree(
          key: _box,
          child: Padding(padding: widget.padding, child: widget.child),
        ),
      ),
    );
  }

  /// A perforation at [y] (from the top) appears or moves; null: it left.
  void _report(Object id, double? y) {
    _ys[id] = y;
    if (y == null) _ys.remove(id);
    final list = _ys.values.whereType<double>().toList()..sort();
    if (listEquals(list, _notches.value)) return;
    _notches.value = list;
  }

  final Map<Object, double?> _ys = {};
}

class _TicketScope extends InheritedWidget {
  final _TicketState state;
  const _TicketScope({required this.state, required super.child});

  @override
  bool updateShouldNotify(_TicketScope o) => o.state != state;
}

Path _ticketPath(
  Size size,
  BorderRadius radius,
  List<double> notches, {
  double inset = 0,
}) {
  final shape =
      Path()..addRRect(radius.toRRect(Offset.zero & size).deflate(inset));
  if (notches.isEmpty) return shape;
  final holes = Path();
  for (final y in notches) {
    for (final x in [0.0, size.width]) {
      holes.addOval(
        Rect.fromCircle(center: Offset(x, y), radius: _notch + inset),
      );
    }
  }
  return Path.combine(PathOperation.difference, shape, holes);
}

class _TicketClip extends CustomClipper<Path> {
  final BorderRadius radius;
  final List<double> notches;
  const _TicketClip(this.radius, this.notches);

  @override
  Path getClip(Size size) => _ticketPath(size, radius, notches);

  @override
  bool shouldReclip(_TicketClip o) =>
      o.radius != radius || !listEquals(o.notches, notches);
}

class _TicketShadow extends CustomPainter {
  final BorderRadius radius;
  final List<double> notches;
  final BondiColors c;
  final bool elevated;
  const _TicketShadow(
    this.radius,
    this.notches,
    this.c, {
    required this.elevated,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = _ticketPath(size, radius, notches);
    // A soft one, close below…
    canvas.drawPath(
      path.shift(Offset(0, elevated ? 6 : 3)),
      Paint()
        ..color = c.shadow
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, elevated ? 9 : 5),
    );
    // …and the paper's edge on the map, almost sharp.
    canvas.drawPath(
      path.shift(const Offset(0, 1.5)),
      Paint()
        ..color = c.shadowNear
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.8),
    );
  }

  @override
  bool shouldRepaint(_TicketShadow o) =>
      o.radius != radius ||
      !listEquals(o.notches, notches) ||
      o.c != c ||
      o.elevated != elevated;
}

/// The paper: a faint gradient (light from above) and its grain.
class _Paper extends CustomPainter {
  final BondiColors c;
  final bool flat;
  const _Paper(this.c, {required this.flat});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    if (flat) {
      canvas.drawRect(rect, Paint()..color = c.sheetSolid);
      return;
    }
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [c.sheetAbove, c.sheetBelow],
        ).createShader(rect),
    );
    final (dark, light) = _grain(size);
    canvas.drawRawPoints(
      PointMode.points,
      dark,
      Paint()
        ..color = c.text.withValues(alpha: 0.07)
        ..strokeWidth = 1
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawRawPoints(
      PointMode.points,
      light,
      Paint()
        ..color = c.sheetAbove.withValues(alpha: 0.9)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
  }

  /// Fibers of the paper: the same for the same size (no shimmer while
  /// redrawing), one dot every ~70 px².
  static (Float32List, Float32List) _grain(Size size) {
    final key = '${size.width.round()}x${size.height.round()}';
    return _cache[key] ??= () {
      final r = math.Random(size.width.round() * 31 + size.height.round());
      final n = (size.width * size.height / 70).round();
      Float32List dots(int n) {
        final l = Float32List(n * 2);
        for (var i = 0; i < n; i++) {
          l[i * 2] = r.nextDouble() * size.width;
          l[i * 2 + 1] = r.nextDouble() * size.height;
        }
        return l;
      }

      if (_cache.length > 24) _cache.clear();
      return (dots(n), dots(n ~/ 2));
    }();
  }

  static final Map<String, (Float32List, Float32List)> _cache = {};

  @override
  bool shouldRepaint(_Paper o) => o.c != c || o.flat != flat;
}

/// The rule printed inside the edge, going around the notches.
class _Rule extends CustomPainter {
  final BorderRadius radius;
  final List<double> notches;
  final BondiColors c;
  const _Rule(this.radius, this.notches, this.c);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      _ticketPath(size, radius, notches, inset: _ruleInset),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = c.borderShadow,
    );
  }

  @override
  bool shouldRepaint(_Rule o) =>
      o.radius != radius || !listEquals(o.notches, notches) || o.c != c;
}

/// Where a ticket tears: in Boleto, a dashed line and the two notches in the
/// sheet's edges, at this height. In Rambla, nothing (no room taken).
class Perforation extends StatefulWidget {
  const Perforation({super.key});

  @override
  State<Perforation> createState() => _PerforationState();
}

class _PerforationState extends State<Perforation> {
  _TicketState? _ticket;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final t = context.dependOnInheritedWidgetOfExactType<_TicketScope>()?.state;
    if (t != _ticket) {
      _ticket?._report(this, null);
      _ticket = t;
    }
  }

  @override
  void dispose() {
    final t = _ticket;
    if (t != null) {
      // After the frame: the ticket rebuilds without this notch.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (t.mounted) t._report(this, null);
      });
    }
    super.dispose();
  }

  void _place() {
    final t = _ticket;
    if (t == null || !mounted) return;
    final me = context.findRenderObject() as RenderBox?;
    final box = t._box.currentContext?.findRenderObject() as RenderBox?;
    if (me == null || box == null || !me.attached || !box.attached) return;
    final y = me.localToGlobal(me.size.center(Offset.zero), ancestor: box).dy;
    // The padding of the ticket is inside the box: its top is the ticket's.
    t._report(this, y);
  }

  @override
  Widget build(BuildContext context) {
    if (!BondiLook.of(context).printed || _ticket == null) {
      return const SizedBox.shrink();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _place());
    final c = BondiColors.of(context);
    return SizedBox(
      height: 18,
      child: CustomPaint(
        painter: _Dashes(c.text.withValues(alpha: 0.28)),
        size: const Size(double.infinity, 18),
      ),
    );
  }
}

class _Dashes extends CustomPainter {
  final Color color;
  const _Dashes(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final p =
        Paint()
          ..color = color
          ..strokeWidth = 1.2;
    for (var x = 6.0; x < size.width - 6; x += 9) {
      canvas.drawLine(Offset(x, y), Offset(x + 4.5, y), p);
    }
  }

  @override
  bool shouldRepaint(_Dashes o) => o.color != color;
}

/// Layer on top of the sheet (rows, inner cards).
class Layer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius radio;
  final Color? color;
  const Layer({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.radio = const BorderRadius.all(Radius.circular(16)),
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.layer,
        borderRadius: BondiLook.of(context).corners(radio),
        border: Border.all(color: c.layerBorder, width: 1),
      ),
      child: child,
    );
  }
}

/// Sinks slightly when touched (physical response, before anything happens).
class Pressable extends StatefulWidget {
  final Widget child;
  const Pressable({super.key, required this.child});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _setDown(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: (_) => _setDown(true),
      onPointerUp: (_) => _setDown(false),
      onPointerCancel: (_) => _setDown(false),
      child:
          BondiLook.of(context).printed
              // Paper is pressed into the table: it goes down a little, it
              // does not shrink.
              ? AnimatedSlide(
                offset: Offset(0, _down ? 0.04 : 0),
                duration: Duration(milliseconds: still ? 0 : 70),
                curve: Curves.easeOut,
                child: widget.child,
              )
              : AnimatedScale(
                scale: _down ? 0.94 : 1,
                duration: Duration(milliseconds: still ? 0 : 140),
                curve: Curves.easeOut,
                child: widget.child,
              ),
    );
  }
}

/// Round button (recenter, theme, close, itinerary).
class SheetButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  const SheetButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = BondiColors.of(context);
    // One node for a screen reader: a button, its name, its action.
    return Semantics(
      button: true,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Pressable(
        child: Sheet(
          padding: EdgeInsets.zero,
          radio: BorderRadius.circular(28),
          elevated: false,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              customBorder:
                  BondiLook.of(context).printed
                      ? RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                      )
                      : const CircleBorder(),
              child: SizedBox(
                width: 52,
                height: 52,
                child: BIcon(icon, color: color ?? c.text),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

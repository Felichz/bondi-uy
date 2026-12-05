// When "Cielo" moves on to the next sky of the day, the screen fades from
// the old look into the new one instead of jumping. A look the person picks
// (another style, light or dark, contrast) changes at once: a tap answers
// right away. Each sky is a whole style (its letters,
// its drawing, its corners), so the colors cannot drift on their own: the
// app is rebuilt with the new style and a picture of the old screen, taken
// just before, fades out over it.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

class LookFade extends StatefulWidget {
  /// What the look is; a new value fades.
  final Object look;

  /// What the person chose; when it changes, the new look is a cut.
  final Object choice;

  /// No fade, a cut (reduce motion).
  final bool still;
  final Widget child;

  const LookFade({
    super.key,
    required this.look,
    required this.child,
    this.choice = const Object(),
    this.still = false,
  });

  static const duration = Duration(milliseconds: 1100);

  @override
  State<LookFade> createState() => _LookFadeState();
}

class _LookFadeState extends State<LookFade>
    with SingleTickerProviderStateMixin {
  final _shot = GlobalKey();
  late final AnimationController _fade;
  ui.Image? _old;

  @override
  void initState() {
    super.initState();
    _fade = AnimationController(vsync: this, duration: LookFade.duration)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _drop();
      });
  }

  @override
  void didUpdateWidget(LookFade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.look == widget.look ||
        oldWidget.choice != widget.choice ||
        widget.still) {
      return;
    }
    final box = _shot.currentContext?.findRenderObject();
    final image = box is _RenderShot ? box.take() : null;
    if (image == null) return;
    _old?.dispose();
    _old = image;
    _fade.forward(from: 0);
  }

  void _drop() {
    if (!mounted) return;
    setState(() {
      _old?.dispose();
      _old = null;
    });
  }

  @override
  void dispose() {
    _fade.dispose();
    _old?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final old = _old;
    return _Shot(
      key: _shot,
      child: Stack(
        textDirection: TextDirection.ltr,
        fit: StackFit.passthrough,
        children: [
          widget.child,
          if (old != null)
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: FadeTransition(
                    opacity: ReverseAnimation(
                      CurvedAnimation(parent: _fade, curve: Curves.easeInOut),
                    ),
                    child: RawImage(image: old, fit: BoxFit.fill),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A repaint boundary that can hand over what it painted last.
class _Shot extends SingleChildRenderObjectWidget {
  const _Shot({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderShot();
}

class _RenderShot extends RenderProxyBox {
  @override
  bool get isRepaintBoundary => true;

  /// The last frame painted, or null if there is none yet.
  ui.Image? take() {
    final l = layer;
    if (l is! OffsetLayer || !hasSize || size.isEmpty) return null;
    try {
      return l.toImageSync(
        Offset.zero & size,
        pixelRatio:
            WidgetsBinding
                .instance
                .platformDispatcher
                .implicitView
                ?.devicePixelRatio ??
            1,
      );
    } catch (_) {
      return null;
    }
  }
}

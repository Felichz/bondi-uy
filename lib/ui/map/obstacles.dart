// Floating controls over the map (the camera button, the re-center button, a
// notice) tell the map where they are, so it keeps its balloons and street
// names out from under them.

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where the floating controls are, in screen coordinates.
class MapObstacles extends ChangeNotifier {
  final Map<Object, Rect> _rects = {};
  bool _disposed = false;

  Iterable<Rect> get rects => _rects.values;

  /// [rect] null: the control is gone (or hidden). A control that leaves
  /// reports it after the frame, and when the whole app closes that is
  /// after this registry was disposed: then there is nobody to tell.
  void report(Object id, Rect? rect) {
    if (_disposed) return;
    if (rect == null) {
      if (_rects.remove(id) == null) return;
    } else {
      if (_rects[id] == rect) return;
      _rects[id] = rect;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

final mapObstaclesProvider = Provider<MapObstacles>((ref) {
  final o = MapObstacles();
  ref.onDispose(o.dispose);
  return o;
});

/// Marks [child] as something that covers the map while [active].
class MapObstacle extends ConsumerStatefulWidget {
  final Widget child;
  final bool active;
  const MapObstacle({super.key, required this.child, this.active = true});

  @override
  ConsumerState<MapObstacle> createState() => _MapObstacleState();
}

class _MapObstacleState extends ConsumerState<MapObstacle> {
  final _id = Object();
  late MapObstacles _obstacles;
  bool _pending = false;

  /// After this frame, once: where it ended up.
  void _schedule() {
    if (_pending) return;
    _pending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pending = false;
      _measure();
    });
  }

  void _measure() {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (!widget.active || box is! RenderBox || !box.hasSize) {
      _obstacles.report(_id, null);
      return;
    }
    _obstacles.report(
      _id,
      MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      ),
    );
  }

  @override
  void dispose() {
    // After the frame: its listeners rebuild, and this is no time for that.
    final obstacles = _obstacles, id = _id;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => obstacles.report(id, null),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _obstacles = ref.watch(mapObstaclesProvider);
    // Measured after every frame it is painted in, not only when rebuilt: a
    // control also moves without rebuilding (a notice that grows in with a
    // scale animation, a panel above it that changes height), and the map
    // must not keep avoiding where it used to be.
    _schedule();
    return _OnPaint(onPaint: _schedule, child: widget.child);
  }
}

class _OnPaint extends SingleChildRenderObjectWidget {
  final VoidCallback onPaint;
  const _OnPaint({required this.onPaint, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderOnPaint(onPaint);

  @override
  void updateRenderObject(BuildContext context, _RenderOnPaint r) =>
      r.onPaint = onPaint;
}

class _RenderOnPaint extends RenderProxyBox {
  VoidCallback onPaint;
  _RenderOnPaint(this.onPaint);

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    onPaint();
  }
}

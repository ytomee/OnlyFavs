import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:visibility_detector/visibility_detector.dart';

class PostViewObserver extends StatefulWidget {
  const PostViewObserver({
    super.key,
    required this.isActive,
    required this.onViewed,
    required this.child,
  });

  final bool isActive;
  final Future<void> Function() onViewed;
  final Widget child;

  @override
  State<PostViewObserver> createState() => _PostViewObserverState();
}

class _PostViewObserverState extends State<PostViewObserver> {
  final _detectorKey = UniqueKey();
  late final AppLifecycleListener _lifecycle;
  ModalRoute<dynamic>? _route;
  Timer? _timer;
  bool _isVisible = false;
  bool _reported = false;

  bool get _canCount {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return _isVisible &&
        widget.isActive &&
        (_route?.isCurrent ?? true) &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed);
  }

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: (_) => _updateTimer());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    _updateTimer();
  }

  @override
  void didUpdateWidget(covariant PostViewObserver oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateTimer();
  }

  void _onVisibilityChanged(VisibilityInfo info) {
    final viewport = RenderAbstractViewport.maybeOf(context.findRenderObject());
    final available = viewport?.paintBounds.size ?? info.size;
    // A tall post can fill the viewport without showing half its full height.
    final targetArea =
        min(info.size.width, available.width) *
        min(info.size.height, available.height);
    final visibleArea = info.visibleBounds.width * info.visibleBounds.height;
    _isVisible = targetArea > 0 && visibleArea >= targetArea / 2;
    _updateTimer();
  }

  void _updateTimer() {
    if (!_canCount) {
      _timer?.cancel();
      _timer = null;
      _reported = false;
      return;
    }
    if (_reported) return;
    _timer ??= Timer(const Duration(seconds: 5), () {
      _timer = null;
      if (!_canCount) return;
      _reported = true;
      unawaited(widget.onViewed());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    VisibilityDetectorController.instance.forget(_detectorKey);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => VisibilityDetector(
    key: _detectorKey,
    onVisibilityChanged: _onVisibilityChanged,
    child: widget.child,
  );
}

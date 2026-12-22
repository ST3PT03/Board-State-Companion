import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Screen edge from which a directional modal sheet enters and anchors.
enum SheetEdge { top, bottom, left, right }

/// Presents a modal sheet anchored to and sliding in from [edge].
Future<T?> showDirectionalSheet<T>({
  required BuildContext context,
  required SheetEdge edge,
  required WidgetBuilder builder,
  Color? backgroundColor,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor =
      backgroundColor ?? (isDark ? AppTheme.surface : Colors.white);

  final Alignment alignment;
  final BorderRadius borderRadius;
  final Offset beginOffset;

  switch (edge) {
    case SheetEdge.top:
      alignment = Alignment.topCenter;
      borderRadius = const BorderRadius.vertical(bottom: Radius.circular(22));
      beginOffset = const Offset(0, -1);
    case SheetEdge.bottom:
      alignment = Alignment.bottomCenter;
      borderRadius = const BorderRadius.vertical(top: Radius.circular(22));
      beginOffset = const Offset(0, 1);
    case SheetEdge.left:
      alignment = Alignment.centerLeft;
      borderRadius = const BorderRadius.horizontal(right: Radius.circular(22));
      beginOffset = const Offset(-1, 0);
    case SheetEdge.right:
      alignment = Alignment.centerRight;
      borderRadius = const BorderRadius.horizontal(left: Radius.circular(22));
      beginOffset = const Offset(1, 0);
  }

  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (dialogContext, _, _) {
      final size = MediaQuery.sizeOf(dialogContext);
      final Widget panel = Material(
        color: surfaceColor,
        elevation: 16,
        clipBehavior: Clip.antiAlias,
        borderRadius: borderRadius,
        child: SafeArea(
          top: edge != SheetEdge.bottom,
          bottom: edge != SheetEdge.top,
          left: edge != SheetEdge.right,
          right: edge != SheetEdge.left,
          child: builder(dialogContext),
        ),
      );

      final Widget sizedPanel;
      switch (edge) {
        case SheetEdge.top:
        case SheetEdge.bottom:
          sizedPanel = ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 620,
              maxHeight: size.height * 0.88,
            ),
            child: panel,
          );
        case SheetEdge.left:
        case SheetEdge.right:
          sizedPanel = SizedBox(
            width: (size.width * 0.90).clamp(280.0, 520.0),
            height: size.height,
            child: panel,
          );
      }

      return Align(
        alignment: alignment,
        child: _SwipeDismissibleSheet(
          edge: edge,
          child: sizedPanel,
        ),
      );
    },
    transitionBuilder: (_, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return SlideTransition(
        position: Tween<Offset>(
          begin: beginOffset,
          end: Offset.zero,
        ).animate(curved),
        child: child,
      );
    },
  );
}

/// Wraps a directional modal sheet so swiping in the opposite direction of
/// entry dismisses it without conflicting with inner vertical scrollables.
class _SwipeDismissibleSheet extends StatefulWidget {
  const _SwipeDismissibleSheet({
    required this.edge,
    required this.child,
  });

  final SheetEdge edge;
  final Widget child;

  @override
  State<_SwipeDismissibleSheet> createState() => _SwipeDismissibleSheetState();
}

class _SwipeDismissibleSheetState extends State<_SwipeDismissibleSheet> {
  Offset? _startPosition;
  Duration? _startTime;
  double _scrollDelta = 0;
  bool _dismissed = false;

  void _handlePointerDown(PointerDownEvent event) {
    _startPosition = event.position;
    _startTime = event.timeStamp;
    _scrollDelta = 0;
  }

  void _handlePointerUp(PointerUpEvent event) {
    final start = _startPosition;
    final startTime = _startTime;
    _startPosition = null;
    _startTime = null;
    if (_dismissed || start == null || startTime == null) return;

    final dx = event.position.dx - start.dx;
    final dy = event.position.dy - start.dy;
    final dtSeconds =
        ((event.timeStamp - startTime).inMicroseconds / 1e6).clamp(0.016, 10.0);
    final vx = dx / dtSeconds;
    final vy = dy / dtSeconds;

    final shouldDismiss = switch (widget.edge) {
      SheetEdge.left =>
        dx.abs() > dy.abs() * 1.2 && (dx < -65 || vx < -360),
      SheetEdge.right =>
        dx.abs() > dy.abs() * 1.2 && (dx > 65 || vx > 360),
      SheetEdge.top =>
        dy.abs() > dx.abs() * 1.2 &&
            _scrollDelta < 12 &&
            (dy < -65 || vy < -360),
      SheetEdge.bottom =>
        dy.abs() > dx.abs() * 1.2 &&
            _scrollDelta < 12 &&
            (dy > 65 || vy > 360),
    };

    if (shouldDismiss) {
      _dismissed = true;
      Navigator.of(context).maybePop();
    }
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    _startPosition = null;
    _startTime = null;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollUpdateNotification) {
          _scrollDelta += notification.scrollDelta?.abs() ?? 0;
        }
        return false;
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _handlePointerDown,
        onPointerUp: _handlePointerUp,
        onPointerCancel: _handlePointerCancel,
        child: widget.child,
      ),
    );
  }
}

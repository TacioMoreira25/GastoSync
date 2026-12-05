import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Breakpoints únicos da aplicação para manter consistência entre Web e Mobile.
class AppBreakpoints {
  AppBreakpoints._();

  static const double compactMobile = 360;
  static const double mobile = 600;
  static const double tablet = 900;
  static const double desktop = 1024;
}

extension AppResponsiveContext on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;

  bool get isCompactMobile => screenWidth < AppBreakpoints.compactMobile;
  bool get isMobile => screenWidth < AppBreakpoints.mobile;
  bool get isTablet =>
      screenWidth >= AppBreakpoints.mobile &&
      screenWidth < AppBreakpoints.desktop;
  bool get isDesktop => screenWidth >= AppBreakpoints.desktop;

  /// Verdadeiro em dispositivos móveis nativos onde o toque é a entrada principal.
  bool get isTouchPrimary =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  double get pageHorizontalPadding =>
      isDesktop ? 28.0 : (isCompactMobile ? 12.0 : 16.0);
}

/// Tooltip adaptativo: ativo apenas em Web/Desktop para evitar que
/// `LongPressGestureRecognizer` roube gestos de arraste em telas touch.
class AdaptiveTooltip extends StatelessWidget {
  const AdaptiveTooltip({
    super.key,
    required this.message,
    required this.child,
  });

  final String message;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (context.isTouchPrimary) {
      return child;
    }
    return Tooltip(
      message: message,
      child: child,
    );
  }
}

/// Alça de arraste padronizada com área mínima de toque (44×44dp) e cursor grab no Web.
class TouchDragHandle extends StatelessWidget {
  const TouchDragHandle({
    super.key,
    this.tooltip = 'Mover item',
    this.color = AppTheme.textMuted,
    this.iconSize = 20,
  });

  final String tooltip;
  final Color color;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      child: AdaptiveTooltip(
        message: tooltip,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Icon(
              Icons.drag_indicator_rounded,
              size: iconSize,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

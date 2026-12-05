import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/settings/domain/models/user_profile.dart';
import '../theme/app_theme.dart';
import 'gastosync_notifications_modal.dart';

export '../../features/fibo_chat/fibo_chat.dart';
export 'gastosync_notifications_modal.dart';

/// Widget isolado do logotipo GastoSync (ícone verde 'G' + texto 'GastoSync')
class GastoSyncBrandLogo extends StatelessWidget {
  const GastoSyncBrandLogo({
    this.iconSize = 24,
    this.fontSize = 14,
    this.textColor = Colors.white,
    super.key,
  });

  final double iconSize;
  final double fontSize;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: iconSize,
          height: iconSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppTheme.emeraldPrimary,
            borderRadius: BorderRadius.circular(iconSize * 0.28),
          ),
          child: Text(
            'G',
            style: TextStyle(
              color: Colors.white,
              fontSize: iconSize * 0.58,
              fontWeight: FontWeight.w800,
              height: 1.0,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'GastoSync',
          style: TextStyle(
            color: textColor,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }
}

/// Avatar circular/arredondado com as iniciais dinâmicas do usuário
class GastoSyncUserAvatar extends StatelessWidget {
  const GastoSyncUserAvatar({
    required this.initials,
    this.size = 36,
    this.backgroundColor = AppTheme.emeraldPrimary,
    this.textColor = Colors.white,
    this.onTap,
    super.key,
  });

  final String initials;
  final double size;
  final Color backgroundColor;
  final Color textColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final avatar = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.18),
          width: 1.5,
        ),
      ),
      child: Text(
        initials,
        style: TextStyle(
          color: textColor,
          fontSize: size * 0.38,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
    );

    if (onTap == null) return avatar;
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: avatar,
    );
  }
}

/// Cabeçalho superior escuro para dispositivos móveis (< 800dp) conforme protótipo Figma v2 (FR-012)
class GastoSyncMobileHeader extends ConsumerWidget {
  const GastoSyncMobileHeader({
    this.eyebrow,
    this.title,
    this.trailingBadge,
    this.onNotificationTap,
    this.onAvatarTap,
    super.key,
  });

  final String? eyebrow;
  final String? title;
  final Widget? trailingBadge;
  final VoidCallback? onNotificationTap;
  final VoidCallback? onAvatarTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider);
    final effectiveTitle = title ?? 'Olá, ${profile.firstName}';

    return Container(
      key: const Key('gastosync_mobile_header'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
      decoration: const BoxDecoration(
        color: AppTheme.navyDark,
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Flexible(
                  child: GastoSyncBrandLogo(
                    iconSize: 22,
                    fontSize: 13,
                    textColor: Colors.white,
                  ),
                ),
                if (trailingBadge != null) ...[
                  const SizedBox(width: 8),
                  Flexible(child: trailingBadge!),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (eyebrow != null && eyebrow!.isNotEmpty) ...[
                        Text(
                          eyebrow!.toUpperCase(),
                          style: const TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 2),
                      ],
                      Text(
                        effectiveTitle,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.4,
                        ),
                      ),
                    ],
                  ),
                ),
                _NotificationBellButton(
                  iconColor: Colors.white,
                  backgroundColor: AppTheme.navySurface,
                  onTap: onNotificationTap,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Barra superior clara para Web / Desktop (>= 800dp) com sino de notificações (FR-013)
class GastoSyncWebTopBar extends ConsumerWidget {
  const GastoSyncWebTopBar({
    this.title,
    this.subtitle,
    this.syncStatusLabel = '',
    this.onNotificationTap,
    this.onAvatarTap,
    super.key,
  });

  final String? title;
  final String? subtitle;
  final String syncStatusLabel;
  final VoidCallback? onNotificationTap;
  final VoidCallback? onAvatarTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider);
    final effectiveTitle = title ?? 'Olá, ${profile.firstName}';

    return Container(
      key: const Key('gastosync_web_top_bar'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
      decoration: const BoxDecoration(
        color: AppTheme.cardSurface,
        border: Border(
          bottom: BorderSide(color: AppTheme.cardBorder, width: 1),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  effectiveTitle,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: const TextStyle(
                      color: AppTheme.textMuted,
                      fontSize: 13,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (syncStatusLabel.trim().isNotEmpty) ...[
            Container(
              key: const Key('web_top_bar_sync_badge'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: AppTheme.emeraldBadgeDecoration,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AppTheme.emeraldPrimary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    syncStatusLabel,
                    style: const TextStyle(
                      color: AppTheme.emeraldDeep,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
          ],
          _NotificationBellButton(
            iconColor: AppTheme.textSecondary,
            backgroundColor: AppTheme.subtleSurface,
            onTap: onNotificationTap,
          ),
        ],
      ),
    );
  }
}

class _NotificationBellButton extends ConsumerWidget {
  const _NotificationBellButton({
    required this.iconColor,
    required this.backgroundColor,
    this.onTap,
  });

  final Color iconColor;
  final Color backgroundColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final hasUnread = unreadCount > 0;
    final badgeLabel = unreadCount > 9 ? '9+' : '$unreadCount';

    return Tooltip(
      message: hasUnread
          ? 'Notificações ($unreadCount não lida${unreadCount > 1 ? "s" : ""})'
          : 'Notificações',
      child: InkWell(
        key: const Key('gastosync_notification_bell_button'),
        onTap: onTap ?? () => GastoSyncNotificationsModal.show(context),
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: backgroundColor,
            shape: BoxShape.circle,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Icon(
                hasUnread
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_none_rounded,
                size: 20,
                color: iconColor,
              ),
              if (hasUnread)
                Positioned(
                  top: 3,
                  right: 3,
                  child: Container(
                    key: const Key('notification_bell_unread_badge'),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppTheme.errorColor,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: backgroundColor,
                        width: 1.5,
                      ),
                    ),
                    child: Text(
                      badgeLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        height: 1.0,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Logo vetorial oficial da IA GastoSync: "G" estilizado em anel + faísca de IA.
///
/// Desenhada via [CustomPainter] para ficar nítida em qualquer tamanho/DPI
/// (Mobile, Web e Desktop), sem depender de assets rasterizados.
/// - [glyphColor]: cor do "G" (branco por padrão, para fundos escuros).
/// - [monochrome]: quando `true`, a faísca usa a mesma cor do "G"
///   (útil sobre fundos esmeralda, onde o gradiente verde perderia contraste).

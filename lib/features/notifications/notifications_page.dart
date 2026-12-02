import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/branding/refresh_pull.dart';
import '../../core/theme/app_icons.dart';
import '../../core/routing/role_landing.dart';
import '../../core/branding/branding_controller.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_empty_view.dart';
import '../../core/widgets/app_notice.dart';
import '../../core/widgets/app_status_chip.dart';
import '../../core/widgets/organization_panel_app_bar.dart';
import '../settings/presentation/settings_copy.dart';
import '../auth/presentation/state/auth_controller.dart';
import '../jury/data/models/jury_models.dart';
import '../jury/presentation/providers/jury_providers.dart';
import 'notification_destination.dart';
import 'notification_item.dart';
import 'notification_presentation.dart';
import 'notification_widgets.dart';
import 'notifications_controller.dart';
import 'notifications_state.dart';
import 'presentation/widgets/notifications_loading_view.dart';

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  NotificationFilter _filter = NotificationFilter.all;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsControllerProvider);
    final controller = ref.read(notificationsControllerProvider.notifier);
    final branding = ref.watch(brandingControllerProvider);
    return Scaffold(
      appBar: OrganizationPanelAppBar(
        branding: branding,
        section: 'Avisos',
        onBack: () => context.canPop()
            ? context.pop()
            : context.go(landingPathForRole(
                ref.read(authControllerProvider).user?.role,
              )),
        actions: [
          if (state.unreadCount > 0)
            IconButton(
              tooltip: SettingsCopy.of(context).t('Marcar todas como leídas'),
              onPressed:
                  state.updatingId != 'all' ? controller.markAllRead : null,
              icon: const Icon(PhosphorIconsRegular.checks),
            ),
        ],
      ),
      body: _content(state, controller),
    );
  }

  Widget _content(
      NotificationsState state, NotificationsController controller) {
    if (state.loading && state.items.isEmpty) {
      return const NotificationsLoadingView();
    }
    if (state.error != null && state.items.isEmpty) {
      return _ErrorRetry(
        message: state.error!,
        onRetry: controller.load,
      );
    }
    if (state.items.isEmpty) {
      return AppEmptyView(
        icon: PhosphorIconsRegular.bell,
        overline: 'AVISOS',
        title: 'Estás al día',
        message: 'Aquí verás avisos sobre tus ferias y actividades.',
        actionLabel: 'Actualizar avisos',
        onAction: controller.load,
      );
    }

    final visible = state.items
        .where((item) => matchesNotificationFilter(item, _filter))
        .toList(growable: false);
    final now = DateTime.now();
    final grouped = <String, List<NotificationItem>>{};
    for (final item in visible) {
      grouped
          .putIfAbsent(notificationDateGroup(item.createdAt, now), () => [])
          .add(item);
    }
    final theme = Theme.of(context);
    final copy = SettingsCopy.of(context);

    return RefreshIndicator.adaptive(
      onRefresh: () => refreshPull(ref, controller.load),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.l,
          AppSpacing.m,
          AppSpacing.l,
          AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          Text(copy.t('TUS AVISOS'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
              )),
          const SizedBox(height: AppSpacing.xs),
          Text(
              copy.isEnglish
                  ? 'Showing ${state.items.length} of ${state.total} notices'
                  : 'Mostrando ${state.items.length} de ${state.total} avisos',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              )),
          const SizedBox(height: AppSpacing.m),
          NotificationFilterBar(
            selected: _filter,
            items: state.items,
            onSelected: (filter) => setState(() => _filter = filter),
          ),
          const SizedBox(height: AppSpacing.l),
          if (state.error != null) ...[
            NoticeBanner(
                message: state.error!, tone: AppTone.danger, liveRegion: true),
            const SizedBox(height: AppSpacing.m),
          ],
          if (visible.isEmpty)
            const NoticeBanner(
              message:
                  'No hay avisos en este filtro. Puedes cargar más avisos.',
              tone: AppTone.info,
              icon: PhosphorIconsRegular.funnelSimpleX,
            ),
          for (final group in grouped.entries) ...[
            NotificationDateHeader(label: group.key, count: group.value.length),
            const SizedBox(height: AppSpacing.m),
            for (final item in group.value) ...[
              NotificationCard(
                notification: item,
                loading: state.updatingId == item.id,
                onTap: () => _open(controller, item),
              ),
              const SizedBox(height: AppSpacing.m),
            ],
          ],
          if (controller.hasMore) ...[
            AppButton.outlined(
              label: 'Cargar más avisos',
              icon: PhosphorIconsRegular.caretDown,
              onPressed: state.loading ? null : controller.loadMore,
              isLoading: state.loading,
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _open(
      NotificationsController controller, NotificationItem item) async {
    if (!item.isRead && !await controller.markRead(item.id)) return;
    if (!mounted) return;
    final role = ref.read(authControllerProvider).user?.role;
    final fairId = item.metadata['fair_id']?.toString();
    final markedClosed =
        item.metadata['fair_status']?.toString().toUpperCase() == 'CLOSED';
    final assignment = fairId == null
        ? null
        : ref.read(juryFairAssignmentProvider(fairId));
    final fairClosed = markedClosed ||
        assignment?.isFinished == true ||
        assignment?.status == FairStatus.closed;
    final path = notificationPath(
      kind: item.kind,
      role: role,
      fairId: fairId,
      projectId: item.metadata['project_id']?.toString(),
      fairClosed: fairClosed,
    );
    if (path != null) context.push(path);
  }
}

/// Fallo de carga sin avisos en caché: reintento a la vista.
class _ErrorRetry extends StatelessWidget {
  const _ErrorRetry({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.l),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(PhosphorIconsRegular.cloudSlash,
                size: AppDimensions.iconLarge * 2),
            const SizedBox(height: AppSpacing.m),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.m),
            AppButton.outlined(
              label: 'Reintentar',
              icon: PhosphorIconsRegular.arrowClockwise,
              onPressed: onRetry,
            ),
          ],
        ),
      ),
    );
  }
}

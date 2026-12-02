import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/branding/branding_controller.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/organization_panel_app_bar.dart';
import '../../data/models/jury_models.dart';
import '../../../auth/presentation/state/auth_controller.dart';
import '../providers/jury_providers.dart';
import '../projects/fair_projects_body.dart';
import '../widgets/jury_live_refresh.dart';
import '../providers/jury_voting_status_provider.dart';

/// `/jury/fair/:fairId` — proyectos de la feria.
///
/// El backend ya devuelve SOLO los proyectos aprobados de las categorías
/// asignadas al jurado, así que aquí no se re-filtra (regla 7). Esta página solo
/// compone: refresco, app bar y los estados de carga/error/vacío.
class FairProjectsPage extends ConsumerWidget {
  const FairProjectsPage({super.key, required this.fairId});

  final String fairId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(fairProjectsProvider(fairId));
    final branding = ref.watch(brandingControllerProvider);
    Future<void> refresh() async {
      await ref.read(authControllerProvider.notifier).retryBranding();
      await ref.read(juryDashboardProvider.notifier).reload();
      await ref.read(fairProjectsProvider(fairId).notifier).reload();
      ref.invalidate(juryVotingStatusProvider(fairId));
      await ref.read(juryVotingStatusProvider(fairId).future);
    }

    Future<void> poll() async {
      await ref.read(juryDashboardProvider.notifier).reload();
      await ref.read(fairProjectsProvider(fairId).notifier).reload();
      ref.invalidate(juryVotingStatusProvider(fairId));
      await ref.read(juryVotingStatusProvider(fairId).future);
    }

    return JuryLiveRefresh(
      onRefresh: poll,
      child: Scaffold(
        // Progreso, votar y resultados viven ahora en la barra de accesos del
        // cuerpo, con etiqueta visible, en lugar de tres íconos sin texto.
        appBar: OrganizationPanelAppBar(
          branding: branding,
          section: 'Proyectos',
          onBack: () => context.pop(),
        ),
        body: RefreshIndicator.adaptive(
          onRefresh: refresh,
          child: _bodyFor(fairId, projects, refresh),
        ),
      ),
    );
  }
}

Widget _bodyFor(
  String fairId,
  AsyncValue<List<FairProjectModel>> projects,
  Future<void> Function() onRetry,
) {
  final value = projects.valueOrNull;
  if (value != null) {
    return FairProjectsBody(
      fairId: fairId,
      projects: value,
      refreshError: projects.hasError,
    );
  }

  switch (projects) {
    case AsyncLoading():
      return const AppLoader();
    case AsyncError(:final error):
      return AppErrorView(
        message: describeJuryError(error),
        onRetry: onRetry,
      );
    case AsyncData(:final value):
      return FairProjectsBody(fairId: fairId, projects: value);
    default:
      return const AppLoader();
  }
}

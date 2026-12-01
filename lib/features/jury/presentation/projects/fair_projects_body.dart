// fair_projects_body.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_dimensions.dart';
import '../../../../core/widgets/app_notice.dart';
import '../../../settings/presentation/settings_copy.dart';
import '../../../../core/widgets/app_page_layout.dart';
import '../../../../core/widgets/app_section_header.dart';
import '../../../../core/widgets/app_status_chip.dart';
import '../../../../core/widgets/translatable_text.dart';
import '../../data/models/jury_models.dart';
import '../providers/jury_providers.dart';
import '../providers/jury_voting_status_provider.dart';
import 'fair_project_filter.dart';
import 'widgets/declaration_gate.dart';
import 'widgets/fair_actions_bar.dart';
import 'widgets/banners/fair_progress_banner.dart';
import 'widgets/fair_project_card.dart';
import 'widgets/fair_project_filter_bar.dart';
import '../widgets/fair_phase_countdown.dart';

/// Cuerpo de `/jury/fair/:fairId`: cabecera, progreso, accesos y proyectos.
///
/// Se separa de la página porque necesita estado propio (el filtro elegido)
/// mientras la página solo se encarga del refresco, la app bar y los casos de
/// carga.
class FairProjectsBody extends ConsumerStatefulWidget {
  const FairProjectsBody({
    super.key,
    required this.fairId,
    required this.projects,
  });

  final String fairId;
  final List<FairProjectModel> projects;

  @override
  ConsumerState<FairProjectsBody> createState() => _FairProjectsBodyState();
}

class _FairProjectsBodyState extends ConsumerState<FairProjectsBody> {
  FairProjectFilter _filter = FairProjectFilter.all;
  @override
  Widget build(BuildContext context) {
    // El progreso alimenta el banner superior sin pedir un endpoint extra.
    final progress = ref.watch(juryProgressProvider(widget.fairId));
    final votingStatus =
        ref.watch(juryVotingStatusProvider(widget.fairId)).asData?.value;
    final headToHeadCategory =
        votingStatus?.categories.where((c) => c.isHeadToHead).firstOrNull;
    final headToHeadProjects = headToHeadCategory == null
        ? const <FairProjectModel>[]
        : widget.projects
            .where((project) =>
                project.categoryId == headToHeadCategory.id &&
                project.status == 'APPROVED')
            .toList(growable: false);
    final evaluations = ref.watch(myEvaluationsProvider(widget.fairId));
    final assignments = ref.watch(juryDashboardProvider).asData?.value;
    final fairName = fairNameForFairId(
      assignments: assignments ?? const <FairAssignmentModel>[],
      fairId: widget.fairId,
    );
    final theme = Theme.of(context);
    final assignment = ref.watch(juryFairAssignmentProvider(widget.fairId));
    final preview = assignment?.phase == JuryPhase.preview;
    final canEvaluateDirectly = !preview &&
        progress.hasValue &&
        progress.requireValue.declaration != null;
    // Paso obligatorio: sin declaración de imparcialidad no hay rúbrica ni
    // voto (el backend también lo exige).
    final needsDeclaration = !preview &&
        progress.hasValue &&
        progress.requireValue.declaration == null &&
        progress.requireValue.fairStatus == FairStatus.open;

    // Mientras los estados no llegan, no se afirma «Pendiente»: se sabe si un
    // proyecto está evaluado solo cuando la API lo ha confirmado.
    final known = !evaluations.isLoading &&
        !evaluations.hasError &&
        evaluations.valueOrNull != null;
    final submittedIds = known
        ? evaluations.requireValue
            .where((evaluation) => evaluation.submitted)
            .map((evaluation) => evaluation.projectId)
            .toSet()
        : <String>{};
    final visible = known
        ? filterFairProjects(
            projects: widget.projects,
            filter: _filter,
            submittedIds: submittedIds,
          )
        : widget.projects;

    return PageScrollBody(
      // Siempre desplazable para que el pull-to-refresh funcione con poco
      // contenido.
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            SettingsCopy.of(context).t('FERIA ASIGNADA'),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Semantics(
            header: true,
            child: fairName == null
                ? Text(
                    SettingsCopy.of(context).t('Proyectos de tu categoría'),
                    style: theme.textTheme.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  )
                : TranslatableText(
                    fairName,
                    style: theme.textTheme.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
          ),
          const SizedBox(height: AppSpacing.xl),
          if (needsDeclaration) ...[
            DeclarationGate(fairId: widget.fairId),
            const SizedBox(height: AppSpacing.l),
          ],
          if (preview && assignment != null) ...[
            // Vista previa: se estudia sin calificar; el reloj dice cuándo.
            FairPhaseCountdown(fair: assignment),
            const SizedBox(height: AppSpacing.l),
          ] else ...[
            if (progress.hasValue) ...[
              FairProgressBanner(fairId: widget.fairId),
              const SizedBox(height: AppSpacing.l),
            ],
            FairActionsBar(fairId: widget.fairId, locked: needsDeclaration),
          ],
          const SizedBox(height: AppSpacing.xl),
          SectionHeader(
            label: headToHeadCategory != null
                ? 'COMPETENCIA DIRECTA · 2 GRUPOS'
                : 'TU CATEGORÍA',
            title: headToHeadCategory != null
                ? 'Duelo 1 vs 1'
                : 'Proyectos aprobados',
          ),
          if (headToHeadCategory != null) ...[
            const SizedBox(height: AppSpacing.m),
            _HeadToHeadMatchupCard(
              fairId: widget.fairId,
              projects: headToHeadProjects,
              submittedIds: submittedIds,
              known: known,
              canEvaluateDirectly: canEvaluateDirectly,
            ),
          ],
          const SizedBox(height: AppSpacing.m),
          _FiltersSlot(
            evaluations: evaluations,
            filter: _filter,
            projects: widget.projects,
            submittedIds: submittedIds,
            onRetry: () => ref.invalidate(myEvaluationsProvider(widget.fairId)),
            onSelected: (filter) => setState(() => _filter = filter),
          ),
          if (visible.isEmpty)
            const NoticeBanner(
              tone: AppTone.info,
              icon: PhosphorIconsRegular.funnelSimpleX,
              message: 'No hay proyectos en este filtro.',
            ),
          for (final project in visible)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.m),
              child: FairProjectCard(
                fairId: widget.fairId,
                project: project,
                evaluationSubmitted:
                    known ? submittedIds.contains(project.id) : null,
              ),
            ),
        ],
      ),
    );
  }
}

/// Filtros de la lista, o el motivo por el que aún no se pueden mostrar.
///
/// Los tres estados posibles del endpoint (cargando, fallido, listo) se
/// resuelven aquí para que el cuerpo no crezca con `if` anidados.
class _FiltersSlot extends StatelessWidget {
  const _FiltersSlot({
    required this.evaluations,
    required this.filter,
    required this.projects,
    required this.submittedIds,
    required this.onRetry,
    required this.onSelected,
  });

  final AsyncValue<List<JuryEvaluationSummaryModel>> evaluations;
  final FairProjectFilter filter;
  final List<FairProjectModel> projects;
  final Set<String> submittedIds;
  final VoidCallback onRetry;
  final ValueChanged<FairProjectFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    if (evaluations.isLoading) {
      return const LinearProgressIndicator(minHeight: 2);
    }
    if (evaluations.hasError) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const NoticeBanner(
            tone: AppTone.info,
            icon: PhosphorIconsRegular.info,
            message:
                'No pudimos cargar el estado de las rúbricas. Puedes abrir los proyectos y reintentar aquí.',
          ),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(PhosphorIconsRegular.arrowClockwise),
            label: Text(SettingsCopy.of(context).t('Reintentar estados')),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FairProjectFilterBar(
          selected: filter,
          projects: projects,
          submittedIds: submittedIds,
          onSelected: onSelected,
        ),
        const SizedBox(height: AppSpacing.m),
      ],
    );
  }
}

class _HeadToHeadMatchupCard extends StatelessWidget {
  const _HeadToHeadMatchupCard({
    required this.fairId,
    required this.projects,
    required this.submittedIds,
    required this.known,
    required this.canEvaluateDirectly,
  });

  final String fairId;
  final List<FairProjectModel> projects;
  final Set<String> submittedIds;
  final bool known;
  final bool canEvaluateDirectly;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final groupA = projects.isNotEmpty ? projects[0] : null;
    final groupB = projects.length > 1 ? projects[1] : null;

    Widget slot(FairProjectModel? project, String label) {
      if (project == null) {
        return Expanded(
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.m),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Column(
              children: [
                Text(label, style: theme.textTheme.labelSmall),
                const SizedBox(height: 4),
                Text(
                  'Por definir',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        );
      }
      final evaluated = known && submittedIds.contains(project.id);
      return Expanded(
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.m),
          decoration: BoxDecoration(
            color: evaluated
                ? theme.colorScheme.primaryContainer.withValues(alpha: 0.35)
                : theme.colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: evaluated
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outlineVariant,
            ),
          ),
          child: Column(
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                project.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (known) ...[
                const SizedBox(height: 6),
                Text(
                  evaluated ? 'Rúbrica enviada' : 'Pendiente',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: evaluated
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              TextButton.icon(
                onPressed: () => context.push(
                  canEvaluateDirectly
                      ? '/jury/fair/$fairId/project/${project.id}/rubric'
                      : '/jury/fair/$fairId/project/${project.id}',
                ),
                icon: Icon(
                  canEvaluateDirectly
                      ? PhosphorIconsRegular.notePencil
                      : PhosphorIconsRegular.arrowRight,
                  size: 16,
                ),
                label: Text(
                  canEvaluateDirectly
                      ? (evaluated ? 'Ver rúbrica' : 'Evaluar rúbrica')
                      : 'Abrir proyecto',
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.m),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          slot(groupA, 'GRUPO 1'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s),
            child: Column(
              children: [
                Icon(
                  Icons.compare_arrows_rounded,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 2),
                Text(
                  'VS',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
          slot(groupB, 'GRUPO 2'),
        ],
      ),
    );
  }
}

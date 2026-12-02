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
import 'widgets/fair_project_filters_slot.dart';
import 'widgets/head_to_head_matchup_card.dart';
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
    this.refreshError = false,
  });

  final String fairId;
  final List<FairProjectModel> projects;
  final bool refreshError;

  @override
  ConsumerState<FairProjectsBody> createState() => _FairProjectsBodyState();
}

class _FairProjectsBodyState extends ConsumerState<FairProjectsBody> {
  FairProjectFilter _filter = FairProjectFilter.all;
  String? _categoryId;

  @override
  Widget build(BuildContext context) {
    // El progreso alimenta el banner superior sin pedir un endpoint extra.
    final progress = ref.watch(juryProgressProvider(widget.fairId));
    final votingStatus =
        ref.watch(juryVotingStatusProvider(widget.fairId)).asData?.value;
    final categoryOptions = reviewCategoryOptions(
      categories: votingStatus?.categories ?? const [],
      projects: widget.projects,
    );
    final selectedCategory =
        selectedReviewCategory(categoryOptions, _categoryId);
    final showingDuel = selectedCategory?.headToHead == true;
    final categoryProjects = projectsOfCategory(
      projects: widget.projects,
      categoryId: selectedCategory?.id,
    );
    final headToHeadProjects = showingDuel
        ? categoryProjects
            .where((project) => project.status == 'APPROVED')
            .toList(growable: false)
        : const <FairProjectModel>[];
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
    final regularProjects = showingDuel
        ? const <FairProjectModel>[]
        : categoryProjects;
    final visible = known
        ? filterFairProjects(
            projects: regularProjects,
            filter: _filter,
            submittedIds: submittedIds,
          )
        : regularProjects;

    return PageScrollBody(
      // Siempre desplazable para que el pull-to-refresh funcione con poco
      // contenido.
      physics: const AlwaysScrollableScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.refreshError) ...[
            NoticeBanner(
              tone: AppTone.warning,
              icon: PhosphorIconsRegular.warning,
              message: SettingsCopy.of(context).t(
                'No se pudo actualizar la lista; se muestran los últimos datos confirmados.',
              ),
            ),
            const SizedBox(height: AppSpacing.m),
          ],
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
              FairProgressBanner(
                fairId: widget.fairId,
                progress: progress.requireValue,
              ),
              const SizedBox(height: AppSpacing.l),
            ],
            FairActionsBar(fairId: widget.fairId, locked: needsDeclaration),
          ],
          const SizedBox(height: AppSpacing.xl),
          if (categoryOptions.length > 1) ...[
            Wrap(
              spacing: AppSpacing.s,
              runSpacing: AppSpacing.s,
              children: [
                for (final option in categoryOptions)
                  ChoiceChip(
                    label: Text(option.name),
                    selected: option.id == selectedCategory?.id,
                    onSelected: (_) => setState(() {
                      _categoryId = option.id;
                      _filter = FairProjectFilter.all;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.l),
          ],
          SectionHeader(
            label: showingDuel
                ? 'COMPETENCIA DIRECTA · 2 GRUPOS'
                : 'TU CATEGORÍA',
            title: showingDuel
                ? 'Duelo 1 vs 1'
                : categoryOptions.length > 1
                    ? selectedCategory!.name
                    : 'Proyectos aprobados',
          ),
          if (showingDuel && selectedCategory != null) ...[
            const SizedBox(height: AppSpacing.m),
            HeadToHeadMatchupCard(
              projects: headToHeadProjects,
              submittedIds: submittedIds,
              known: known,
              canEvaluateDirectly: canEvaluateDirectly,
              onOpen: () => context.push(
                '/jury/fair/${widget.fairId}/head-to-head/${selectedCategory.id}',
              ),
            ),
          ],
          if (!showingDuel) ...[
            const SizedBox(height: AppSpacing.m),
            FairProjectFiltersSlot(
              evaluations: evaluations,
              filter: _filter,
              projects: regularProjects,
              submittedIds: submittedIds,
              onRetry: () =>
                  ref.invalidate(myEvaluationsProvider(widget.fairId)),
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
        ],
      ),
    );
  }
}

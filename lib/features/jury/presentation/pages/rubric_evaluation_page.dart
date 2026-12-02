import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/config/app_env.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_dimensions.dart';
import '../../../../core/widgets/app_appbar.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_palette.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/app_motion.dart';
import '../../../../core/widgets/app_notice.dart';
import '../../../../core/widgets/app_page_layout.dart';
import '../../../../core/widgets/app_status_chip.dart';
import '../../../../core/widgets/translatable_text.dart';
import '../../../settings/presentation/settings_copy.dart';
import '../../../student_projects/presentation/widgets/project_visuals.dart';
import '../../data/models/jury_models.dart';
import '../providers/jury_providers.dart';
import '../providers/jury_state.dart';
import '../providers/jury_voting_status_provider.dart';
import '../widgets/project_status_chip.dart';
import '../widgets/rubric_form_widgets.dart';
import '../widgets/rubric_matrix_view.dart';
import '../widgets/rubric_availability_refresh.dart';
import '../widgets/rubric_confirm_dialog.dart';

part 'rubric_evaluation_page/rubric_schedule_gate.dart';
part 'rubric_evaluation_page/rubric_form.dart';

/// `/jury/fair/:fairId/project/:projectId/rubric`
///
/// Formulario de la rúbrica de un solo proyecto. Finalizar cierra esa hoja
/// y deja los demás proyectos pendientes.
class RubricEvaluationPage extends ConsumerStatefulWidget {
  const RubricEvaluationPage({
    super.key,
    required this.fairId,
    required this.projectId,
  });

  final String fairId;
  final String projectId;

  @override
  ConsumerState<RubricEvaluationPage> createState() =>
      _RubricEvaluationPageState();
}

class _RubricEvaluationPageState extends ConsumerState<RubricEvaluationPage> {
  RubricArgs get _args =>
      RubricArgs(fairId: widget.fairId, projectId: widget.projectId);

  Future<void> _finalizeRubric({required bool returnToList}) async {
    final state = ref.read(rubricFormProvider(_args));
    final evaluation = state.evaluation;
    double score = 0;
    String projectName = '';
    if (evaluation != null) {
      projectName = evaluation.projectName ?? '';
      if (evaluation.submitted && evaluation.score != null) {
        score = evaluation.score!;
      } else {
        final criteria =
            evaluation.rubric.criteria.where((c) => c.isActive);
        final maximum = criteria.fold<double>(
            0, (sum, c) => sum + c.points);
        if (maximum > 0) {
          final awarded = criteria.fold<double>(
              0, (sum, c) => sum + (state.answers[c.id] ?? 0));
          score = (awarded / maximum * 20).clamp(0, 20);
        }
      }
    }
    final confirmed = await confirmRubricSaveDialog(
      context,
      score: score,
      projectName: projectName,
    );
    if (!confirmed || !mounted) return;

    final saved = await ref.read(rubricFormProvider(_args).notifier).save(
          finalize: true,
        );
    if (!saved || !mounted) return;

    try {
      ref.invalidate(juryProgressProvider(widget.fairId));
      ref.invalidate(myEvaluationsProvider(widget.fairId));
      ref.invalidate(categoryRubricProgressProvider(widget.fairId));
      ref.invalidate(juryVotingStatusProvider(widget.fairId));
      final progressFuture =
          ref.read(juryProgressProvider(widget.fairId).future);
      final evaluationsFuture =
          ref.read(myEvaluationsProvider(widget.fairId).future);
      final projectsFuture =
          ref.read(fairProjectsProvider(widget.fairId).future);
      final progress = await progressFuture;
      final evaluations = await evaluationsFuture;
      final projects = await projectsFuture;
      if (!mounted) return;

      if (returnToList || progress.isComplete) {
        context.go('/jury/fair/${widget.fairId}');
        return;
      }

      final nextProject = nextPendingRubricProject(
        projects: projects,
        evaluations: evaluations,
        currentProjectId: widget.projectId,
        expectedPendingCount: progress.pendingProjects,
      );
      if (nextProject == null) {
        context.go('/jury/fair/${widget.fairId}');
        return;
      }
      context.go(
        '/jury/fair/${widget.fairId}/project/${nextProject.id}/rubric',
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            SettingsCopy.of(context).error(describeJuryError(error)),
          ),
        ),
      );
      context.go('/jury/fair/${widget.fairId}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(rubricFormProvider(_args));
    final controller = ref.read(rubricFormProvider(_args).notifier);
    final progress = ref.watch(juryProgressProvider(widget.fairId)).valueOrNull;
    final listed = ref.watch(fairProjectsProvider(widget.fairId));
    final project = listed.asData?.value
        .where((item) => item.id == widget.projectId)
        .firstOrNull;
    final categoryVote = ref
        .watch(juryVotingStatusProvider(widget.fairId))
        .valueOrNull
        ?.categories
        .where((item) => item.id == project?.categoryId)
        .firstOrNull;
    final juryProgress = ref.watch(juryProgressProvider(widget.fairId));
    final gate = juryRubricGate(state.errorMessage);
    final fair = ref.watch(juryFairAssignmentProvider(widget.fairId));

    return RubricAvailabilityRefresh(
      rubrics: [_args],
      opensAt: fair?.reviewOpensAt ?? fair?.startsAt,
      child: Scaffold(
        appBar: buildCampusVoteAppBar(
          context,
          title: 'Rúbrica',
          actions: [
            if (categoryVote?.tieBreakerActive == true &&
                categoryVote?.hasVoted == false &&
                juryProgress.valueOrNull?.isComplete == true)
              IconButton(
                tooltip: SettingsCopy.of(context).t('Votar en el desempate'),
                icon: const Icon(PhosphorIconsFill.checkSquareOffset),
                onPressed: () =>
                    context.push('/jury/fair/${widget.fairId}/vote'),
              ),
          ],
        ),
        body: state.loading
            ? const AppLoader()
            : !state.hasData
                ? gate == null
                    ? AppErrorView(
                        message: state.errorMessage ??
                            'No se pudo cargar la rúbrica',
                        onRetry: controller.load,
                      )
                    : _RubricScheduleGate(
                        waiting: gate == JuryRubricGate.waiting,
                        startsAt: fair?.reviewOpensAt ?? fair?.startsAt,
                        onCheck: controller.load,
                      )
                : _RubricForm(
                    state: state,
                    controller: controller,
                    project: project,
                    progress: progress,
                    onFinalize: _finalizeRubric,
                    onViewList: () =>
                        context.push('/jury/fair/${widget.fairId}'),
                  ),
      ),
    );
  }
}

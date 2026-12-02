import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_dimensions.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../settings/presentation/settings_copy.dart';
import '../../data/models/jury_models.dart';
import '../providers/jury_providers.dart';
import '../providers/jury_voting_status_provider.dart';
import '../state/rubric_state.dart';
import '../widgets/rubric_availability_refresh.dart';
import 'widgets/head_to_head_result_actions.dart';
import 'widgets/head_to_head_rubric_panel.dart';
import 'widgets/head_to_head_scoreboard.dart';
import 'widgets/head_to_head_submission_actions.dart';

class HeadToHeadEvaluationBody extends ConsumerWidget {
  const HeadToHeadEvaluationBody({
    super.key,
    required this.fairId,
    required this.categoryId,
    required this.opensAt,
    required this.selectedGroup,
    required this.finalizing,
    required this.savingDrafts,
    required this.onGroupSelected,
    required this.onSaveDrafts,
    required this.onFinalize,
  });

  final String fairId;
  final String categoryId;
  final DateTime? opensAt;
  final int selectedGroup;
  final bool finalizing;
  final bool savingDrafts;
  final void Function(int group, RubricArgs currentArgs) onGroupSelected;
  final ValueChanged<List<RubricArgs>> onSaveDrafts;
  final void Function(
    List<RubricArgs> args,
    List<RubricFormState> states,
    List<FairProjectModel> projects,
  ) onFinalize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = SettingsCopy.of(context);
    final projectsAsync = ref.watch(fairProjectsProvider(fairId));
    final statusAsync = ref.watch(juryVotingStatusProvider(fairId));
    final category = statusAsync.valueOrNull?.categories
        .where((item) => item.id == categoryId)
        .firstOrNull;

    return projectsAsync.when(
      loading: () => const AppLoader(),
      error: (error, _) => AppErrorView(
        message: describeJuryError(error),
        onRetry: () => ref.invalidate(fairProjectsProvider(fairId)),
      ),
      data: (projects) => _buildDuel(
        context,
        ref,
        projects,
        statusAsync,
        category,
        copy,
      ),
    );
  }

  Widget _buildDuel(
    BuildContext context,
    WidgetRef ref,
    List<FairProjectModel> projects,
    AsyncValue<VotingStatusModel> statusAsync,
    VotingCategory? category,
    SettingsCopy copy,
  ) {
    final teams = projects
        .where((project) =>
            project.categoryId == categoryId && project.status == 'APPROVED')
        .toList(growable: false);
    if (teams.length != 2) {
      return AppErrorView(
        message: copy.t('El duelo requiere exactamente dos grupos inscritos.'),
        onRetry: () => ref.invalidate(fairProjectsProvider(fairId)),
      );
    }

    final args = [
      for (final team in teams) RubricArgs(fairId: fairId, projectId: team.id)
    ];
    final states = [
      for (final argsForTeam in args)
        ref.watch(rubricFormProvider(argsForTeam)),
    ];
    final controllers = [
      for (final argsForTeam in args)
        ref.read(rubricFormProvider(argsForTeam).notifier),
    ];
    final readyCount =
        states.where((state) => state.submitted || state.canFinalize).length;
    final allSubmitted = states.every((state) => state.submitted);

    if (statusAsync.isLoading && category == null && !allSubmitted) {
      return const AppLoader();
    }
    if (statusAsync.hasError && !allSubmitted) {
      return AppErrorView(
        message: copy.t(
          'No se pudo cargar el estado de la categoría HEAD_TO_HEAD.',
        ),
        onRetry: () => ref.invalidate(juryVotingStatusProvider(fairId)),
      );
    }
    if (category != null && !category.isHeadToHead) {
      return AppErrorView(
        message:
            copy.t('Esta categoría no está configurada como duelo 1 vs 1.'),
        onRetry: () => ref.invalidate(juryVotingStatusProvider(fairId)),
      );
    }
    if (category == null && !allSubmitted) {
      return AppErrorView(
        message: copy.t(
          'No se pudo cargar el estado de la categoría HEAD_TO_HEAD.',
        ),
        onRetry: () => ref.invalidate(juryVotingStatusProvider(fairId)),
      );
    }

    return RubricAvailabilityRefresh(
      rubrics: args,
      opensAt: opensAt,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 760;
          return SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.m,
                    AppSpacing.s,
                    AppSpacing.m,
                    AppSpacing.s,
                  ),
                  child: HeadToHeadScoreboard(
                    projects: teams,
                    states: states,
                    activeGroup: selectedGroup,
                    onGroupTap: !wide && !finalizing && !savingDrafts
                        ? (group) => onGroupSelected(group, args[group])
                        : null,
                  ),
                ),
                if (!wide) _groupSelector(copy, states, args),
                const SizedBox(height: AppSpacing.s),
                Expanded(
                  child: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < 2; i++)
                              Expanded(
                                child: HeadToHeadRubricPanel(
                                  group: i,
                                  project: teams[i],
                                  state: states[i],
                                  controller: controllers[i],
                                ),
                              ),
                          ],
                        )
                      : HeadToHeadRubricPanel(
                          group: selectedGroup,
                          project: teams[selectedGroup],
                          state: states[selectedGroup],
                          controller: controllers[selectedGroup],
                        ),
                ),
                if (allSubmitted)
                  HeadToHeadResultActions(
                    category: category,
                    statusLoading: statusAsync.isLoading,
                    statusFailed: statusAsync.hasError,
                    fairId: fairId,
                    onRetry: () =>
                        ref.invalidate(juryVotingStatusProvider(fairId)),
                  )
                else
                  HeadToHeadSubmissionActions(
                    readyCount: readyCount,
                    finalizing: finalizing,
                    savingDrafts: savingDrafts,
                    onFinalize: () => onFinalize(args, states, teams),
                    onSaveDrafts: () => onSaveDrafts(args),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _groupSelector(
    SettingsCopy copy,
    List<RubricFormState> states,
    List<RubricArgs> args,
  ) {
    final groupName = copy.isEnglish ? 'Group' : 'Grupo';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.m),
      child: SegmentedButton<int>(
        segments: [
          for (var i = 0; i < 2; i++)
            ButtonSegment(
              value: i,
              label: Text(
                '$groupName ${i + 1} '
                '(${states[i].gradedCount}/${states[i].totalCriteria})',
              ),
            ),
        ],
        selected: {selectedGroup},
        onSelectionChanged: finalizing || savingDrafts
            ? null
            : (selected) =>
                onGroupSelected(selected.first, args[selectedGroup]),
      ),
    );
  }
}

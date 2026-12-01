import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_dimensions.dart';
import '../../../../core/theme/app_icons.dart';
import '../../../../core/widgets/app_appbar.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_error_view.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../settings/presentation/settings_copy.dart';
import '../../data/models/jury_models.dart';
import '../providers/jury_providers.dart';
import '../providers/jury_voting_status_provider.dart';
import '../state/rubric_state.dart';
import 'widgets/head_to_head_result_actions.dart';
import 'widgets/head_to_head_rubric_panel.dart';
import 'widgets/head_to_head_scoreboard.dart';

class HeadToHeadEvaluationPage extends ConsumerStatefulWidget {
  const HeadToHeadEvaluationPage({
    super.key,
    required this.fairId,
    required this.categoryId,
  });

  final String fairId;
  final String categoryId;

  @override
  ConsumerState<HeadToHeadEvaluationPage> createState() =>
      _HeadToHeadEvaluationPageState();
}

class _HeadToHeadEvaluationPageState
    extends ConsumerState<HeadToHeadEvaluationPage> {
  int _selectedGroup = 0;
  bool _finalizing = false;
  bool _savingDrafts = false;

  RubricArgs _args(String projectId) =>
      RubricArgs(fairId: widget.fairId, projectId: projectId);

  Future<void> _saveDraftIfNeeded(RubricArgs args) async {
    final controller = ref.read(rubricFormProvider(args).notifier);
    final state = ref.read(rubricFormProvider(args));
    if (!state.hasAnswers || state.submitted || state.saving) return;

    if (!await controller.save(finalize: false) && mounted) {
      final error = ref.read(rubricFormProvider(args)).errorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            SettingsCopy.of(context)
                .error(error ?? 'No se pudo guardar el borrador.'),
          ),
        ),
      );
    }
  }

  void _selectGroup(int group, RubricArgs currentArgs) {
    if (group == _selectedGroup || _finalizing) return;
    setState(() => _selectedGroup = group);
    unawaited(_saveDraftIfNeeded(currentArgs));
  }

  Future<void> _saveDrafts(List<RubricArgs> args) async {
    if (_savingDrafts || _finalizing) return;
    setState(() => _savingDrafts = true);
    try {
      for (var i = 0; i < args.length; i++) {
        final controller = ref.read(rubricFormProvider(args[i]).notifier);
        final state = ref.read(rubricFormProvider(args[i]));
        if (!state.hasAnswers || state.submitted || state.saving) continue;
        if (!await controller.save(finalize: false)) {
          if (mounted) setState(() => _selectedGroup = i);
          return;
        }
      }
    } finally {
      if (mounted) setState(() => _savingDrafts = false);
    }
  }

  Future<void> _finalizeDuel(List<RubricArgs> args) async {
    if (_finalizing) return;
    final copy = SettingsCopy.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final dialogCopy = SettingsCopy.of(dialogContext);
        return AlertDialog(
          title: Text(dialogCopy.t('Finalizar duelo')),
          content: Text(
            dialogCopy.t(
              'Se enviarán las rúbricas pendientes de ambos grupos. Esta acción no se puede deshacer.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(dialogCopy.t('Cancelar')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(dialogCopy.t('Finalizar duelo')),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;

    setState(() => _finalizing = true);
    try {
      for (var i = 0; i < args.length; i++) {
        final controller = ref.read(rubricFormProvider(args[i]).notifier);
        final state = ref.read(rubricFormProvider(args[i]));
        if (state.submitted) continue;
        if (!state.canFinalize) {
          setState(() => _selectedGroup = i);
          return;
        }
        if (!await controller.save(finalize: true)) {
          setState(() => _selectedGroup = i);
          return;
        }
      }

      if (!mounted) return;
      ref.invalidate(juryProgressProvider(widget.fairId));
      ref.invalidate(myEvaluationsProvider(widget.fairId));
      ref.invalidate(categoryRubricProgressProvider(widget.fairId));
      ref.invalidate(juryVotingStatusProvider(widget.fairId));
      await ref.read(juryVotingStatusProvider(widget.fairId).future);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(copy.error(describeJuryError(error))),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _finalizing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = SettingsCopy.of(context);
    final projectsAsync = ref.watch(fairProjectsProvider(widget.fairId));
    final statusAsync = ref.watch(juryVotingStatusProvider(widget.fairId));
    final category = statusAsync.valueOrNull?.categories
        .where((item) => item.id == widget.categoryId)
        .firstOrNull;

    return Scaffold(
      appBar: buildCampusVoteAppBar(
        context,
        title: copy.t('Duelo 1 vs 1'),
      ),
      body: projectsAsync.when(
        loading: () => const AppLoader(),
        error: (error, _) => AppErrorView(
          message: describeJuryError(error),
          onRetry: () => ref.invalidate(fairProjectsProvider(widget.fairId)),
        ),
        data: (projects) =>
            _buildDuel(context, projects, statusAsync, category),
      ),
    );
  }

  Widget _buildDuel(
    BuildContext context,
    List<FairProjectModel> projects,
    AsyncValue<VotingStatusModel> statusAsync,
    VotingCategory? category,
  ) {
    final copy = SettingsCopy.of(context);
    final teams = projects
        .where((project) =>
            project.categoryId == widget.categoryId &&
            project.status == 'APPROVED')
        .toList(growable: false);
    if (teams.length != 2) {
      return AppErrorView(
        message: copy.t('El duelo requiere exactamente dos grupos inscritos.'),
        onRetry: () => ref.invalidate(fairProjectsProvider(widget.fairId)),
      );
    }

    final args = [for (final team in teams) _args(team.id)];
    final states = [
      for (final argsForTeam in args)
        ref.watch(rubricFormProvider(argsForTeam)),
    ];
    final controllers = [
      for (final argsForTeam in args)
        ref.read(rubricFormProvider(argsForTeam).notifier),
    ];
    final ready = [
      for (final state in states) state.submitted || state.canFinalize,
    ];
    final readyCount = ready.where((value) => value).length;
    final allSubmitted = states.every((state) => state.submitted);

    if (statusAsync.isLoading && category == null && !allSubmitted) {
      return const AppLoader();
    }
    if (statusAsync.hasError && !allSubmitted) {
      return AppErrorView(
        message: copy.t(
          'No se pudo cargar el estado de la categoría HEAD_TO_HEAD.',
        ),
        onRetry: () => ref.invalidate(juryVotingStatusProvider(widget.fairId)),
      );
    }
    if (category != null && !category.isHeadToHead) {
      return AppErrorView(
        message:
            copy.t('Esta categoría no está configurada como duelo 1 vs 1.'),
        onRetry: () => ref.invalidate(juryVotingStatusProvider(widget.fairId)),
      );
    }
    if (category == null && !allSubmitted) {
      return AppErrorView(
        message: copy.t(
          'No se pudo cargar el estado de la categoría HEAD_TO_HEAD.',
        ),
        onRetry: () => ref.invalidate(juryVotingStatusProvider(widget.fairId)),
      );
    }

    return LayoutBuilder(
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
                child: HeadToHeadScoreboard(projects: teams, states: states),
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
                        group: _selectedGroup,
                        project: teams[_selectedGroup],
                        state: states[_selectedGroup],
                        controller: controllers[_selectedGroup],
                      ),
              ),
              if (allSubmitted)
                HeadToHeadResultActions(
                  category: category,
                  statusLoading: statusAsync.isLoading,
                  statusFailed: statusAsync.hasError,
                  fairId: widget.fairId,
                  onRetry: () =>
                      ref.invalidate(juryVotingStatusProvider(widget.fairId)),
                )
              else
                _submissionActions(copy, args, readyCount),
            ],
          ),
        );
      },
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
        selected: {_selectedGroup},
        onSelectionChanged: _finalizing || _savingDrafts
            ? null
            : (selected) => _selectGroup(
                  selected.first,
                  args[_selectedGroup],
                ),
      ),
    );
  }

  Widget _submissionActions(
    SettingsCopy copy,
    List<RubricArgs> args,
    int readyCount,
  ) =>
      Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.m,
              AppSpacing.s,
              AppSpacing.m,
              AppSpacing.xs,
            ),
            child: AppButton(
              label: copy.isEnglish
                  ? 'Finish duel and submit rubrics ($readyCount/2)'
                  : 'Finalizar duelo y enviar rúbricas ($readyCount/2)',
              icon: PhosphorIconsRegular.checkCircle,
              isLoading: _finalizing,
              onPressed: readyCount == 2 && !_finalizing && !_savingDrafts
                  ? () => _finalizeDuel(args)
                  : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.m,
              0,
              AppSpacing.m,
              AppSpacing.s,
            ),
            child: AppButton.outlined(
              label: copy.t('Guardar borradores'),
              icon: Icons.save_outlined,
              dense: true,
              isLoading: _savingDrafts,
              onPressed:
                  _finalizing || _savingDrafts ? null : () => _saveDrafts(args),
            ),
          ),
        ],
      );
}

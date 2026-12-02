import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/app_appbar.dart';
import '../../../settings/presentation/settings_copy.dart';
import '../../data/models/jury_models.dart';
import '../providers/jury_providers.dart';
import '../providers/jury_voting_status_provider.dart';
import '../state/rubric_state.dart';
import 'head_to_head_evaluation_body.dart';
import 'widgets/head_to_head_finalize_dialog.dart';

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
        final saved = await controller.save(finalize: false);
        if (!mounted) return;
        if (!saved) {
          setState(() => _selectedGroup = i);
          return;
        }
      }
    } finally {
      if (mounted) setState(() => _savingDrafts = false);
    }
  }

  Future<void> _finalizeDuel(
    List<RubricArgs> args,
    List<RubricFormState> states,
    List<FairProjectModel> projects,
  ) async {
    if (_finalizing) return;
    if (!await confirmHeadToHeadFinalization(
          context,
          states,
          projects,
        ) ||
        !mounted) {
      return;
    }

    setState(() => _finalizing = true);
    try {
      for (var i = 0; i < args.length; i++) {
        final controller = ref.read(rubricFormProvider(args[i]).notifier);
        final state = ref.read(rubricFormProvider(args[i]));
        if (state.submitted) continue;
        if (!state.canFinalize) {
          if (!mounted) return;
          setState(() => _selectedGroup = i);
          return;
        }
        final saved = await controller.save(finalize: true);
        if (!mounted) return;
        if (!saved) {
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
            content: Text(
              SettingsCopy.of(context).error(describeJuryError(error)),
            ),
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
    final fair = ref.watch(juryFairAssignmentProvider(widget.fairId));
    return Scaffold(
      appBar: buildCampusVoteAppBar(
        context,
        title: copy.t('Duelo 1 vs 1'),
      ),
      body: HeadToHeadEvaluationBody(
        fairId: widget.fairId,
        categoryId: widget.categoryId,
        opensAt: fair?.reviewOpensAt ?? fair?.startsAt,
        selectedGroup: _selectedGroup,
        finalizing: _finalizing,
        savingDrafts: _savingDrafts,
        onGroupSelected: _selectGroup,
        onSaveDrafts: (args) => unawaited(_saveDrafts(args)),
        onFinalize: (args, states, projects) =>
            unawaited(_finalizeDuel(args, states, projects)),
      ),
    );
  }
}

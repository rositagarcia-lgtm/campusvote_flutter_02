// forms/jury_rubric_provider.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/models/jury_models.dart';
import '../../../domain/repositories/jury_repository.dart';
import '../../../domain/rubric_levels.dart';
import '../data/jury_dependencies.dart';
import '../fairs/jury_fair_providers.dart';
import '../jury_state.dart';
import '../progress/jury_progress_provider.dart';
import '../../../../../core/feedback/app_haptics.dart';
import '../../../../../core/analytics/app_analytics.dart';

/// Checklist mutable: el toggle de un criterio no debe recargar la hoja.
final rubricFormProvider = StateNotifierProvider.family<RubricFormController,
    RubricFormState, RubricArgs>(RubricFormController.new);

class RubricFormController extends StateNotifier<RubricFormState> {
  RubricFormController(this._ref, this.args) : super(const RubricFormState()) {
    load();
  }

  final Ref _ref;
  final RubricArgs args;

  Future<void>? _loadRequest;

  JuryRepository get _repo => _ref.read(juryRepositoryProvider);

  /// Precarga la hoja del backend y arma `answers` con TODOS los criterios
  /// activos (marcados o no), que es lo que el PUT exige al finalizar.
  Future<void> load() {
    final current = _loadRequest;
    if (current != null) return current;
    final request = _load();
    _loadRequest = request;
    return request.whenComplete(() {
      if (identical(_loadRequest, request)) _loadRequest = null;
    });
  }

  Future<void> _load() async {
    state = state.copyWith(
      loading: true,
      clearError: true,
    );
    try {
      final evaluation =
          await _repo.getProjectRubric(args.fairId, args.projectId);
      final answers = <String, double?>{};
      final levelIds = <String, String?>{};
      for (final criterion in evaluation.rubric.criteria) {
        final chosen = _loadedChoice(criterion, evaluation.responses);
        answers[criterion.id] = chosen?.points;
        levelIds[criterion.id] = chosen?.id;
      }
      state = state.copyWith(
        loading: false,
        evaluation: evaluation,
        answers: answers,
        levelIds: levelIds,
      );
    } catch (e) {
      state =
          state.copyWith(loading: false, errorMessage: describeJuryError(e));
    }
  }

  void select(String criterionId, double points) {
    if (state.locked) return;
    state = state.copyWith(
      answers: {...state.answers, criterionId: points},
      levelIds: {...state.levelIds}..remove(criterionId),
      clearError: true,
      clearSuccess: true,
    );
  }

  void selectLevel(String criterionId, RubricLevel level) {
    if (state.locked) return;
    state = state.copyWith(
      answers: {...state.answers, criterionId: level.points},
      levelIds: {...state.levelIds, criterionId: level.id},
      clearError: true,
      clearSuccess: true,
    );
  }

  RubricLevel? _loadedChoice(
    RubricCriterionModel criterion,
    List<RubricResponseModel> responses,
  ) {
    RubricResponseModel? response;
    for (final item in responses) {
      if (item.criterionId == criterion.id) response = item;
    }
    final levels = criterion.choice;
    if (levels != null) {
      if (response?.levelId != null) {
        for (final level in levels) {
          if (level.id == response!.levelId) return level;
        }
      }
      if (response?.awardedPoints != null) {
        for (final level in levels) {
          if (sameRubricPoints(response!.awardedPoints, level.points)) {
            return level;
          }
        }
      }
      if (response?.checked == true) {
        for (final level in levels) {
          if (sameRubricPoints(criterion.points, level.points)) return level;
        }
      }
      return null;
    }
    if (response == null) return null;
    if (response.awardedPoints != null) {
      return RubricLevel(
        label: '',
        points: response.awardedPoints!,
        text: '',
      );
    }
    return RubricLevel(
      label: '',
      points: response.checked ? criterion.points : 0,
      text: '',
    );
  }

  /// `finalize: false` guarda borrador; `true` cierra la hoja y ya no admite
  /// cambios (el backend responde 409).
  Future<bool> save({required bool finalize}) async {
    if (state.locked) return false;
    if (finalize && !state.allAnswered) {
      state = state.copyWith(
        errorMessage: 'Responde todos los criterios antes de finalizar.',
      );
      return false;
    }
    if (state.answers.values.every((points) => points == null)) {
      state = state.copyWith(
        errorMessage: 'Elige un nivel antes de guardar.',
      );
      return false;
    }
    state = state.copyWith(saving: true, clearError: true, clearSuccess: true);
    try {
      final previous = state.evaluation;
      final saved = await _repo.saveProjectRubric(
        args.fairId,
        args.projectId,
        answers: state.answers,
        levelIds: state.levelIds,
        finalize: finalize,
      );
      final merged = previous == null
          ? saved
          : saved.copyWith(
              rubric: saved.rubric.criteria.isEmpty
                  ? previous.rubric
                  : saved.rubric,
              projectName: saved.projectName ?? previous.projectName,
              projectStatus: saved.projectStatus ?? previous.projectStatus,
              categoryName: saved.categoryName ?? previous.categoryName,
            );
      state = state.copyWith(
        saving: false,
        evaluation: merged,
        successMessage:
            finalize ? 'Evaluación finalizada.' : 'Borrador guardado.',
      );
      if (finalize) _ref.invalidate(juryProgressProvider(args.fairId));
      _ref.invalidate(myEvaluationsProvider(args.fairId));
      AppAnalytics.event(
          finalize ? 'jury_rubric_finalized' : 'jury_rubric_draft_saved');
      AppHaptics.success();
      return true;
    } catch (e) {
      state = state.copyWith(saving: false, errorMessage: describeJuryError(e));
      return false;
    }
  }
}

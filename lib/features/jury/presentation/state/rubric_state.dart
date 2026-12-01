// rubric_state.dart

import '../../data/models/jury_models.dart';

/// Identifica un proyecto dentro de una feria (clave de los providers family).
class RubricArgs {
  const RubricArgs({required this.fairId, required this.projectId});

  final String fairId;
  final String projectId;

  @override
  bool operator ==(Object other) =>
      other is RubricArgs &&
      other.fairId == fairId &&
      other.projectId == projectId;

  @override
  int get hashCode => Object.hash(fairId, projectId);
}

/// Plan for the adaptive primary/secondary submit actions.
class RubricSubmissionPlan {
  const RubricSubmissionPlan({
    required this.completedProjects,
    required this.totalProjects,
  });

  final int completedProjects;
  final int totalProjects;

  int get completedAfterSubmit => completedProjects + 1;

  bool get completesAll =>
      totalProjects > 0 && completedAfterSubmit >= totalProjects;

  bool get hasPendingProjects =>
      totalProjects > 0 && completedAfterSubmit < totalProjects;

  String progressLabel({required bool english}) => english
      ? 'Evaluated: $completedProjects / $totalProjects'
      : 'Evaluados: $completedProjects / $totalProjects';

  String primaryLabel({required bool english}) {
    if (totalProjects <= 0) {
      return english
          ? 'Submit and return to the list'
          : 'Enviar y volver a la lista';
    }
    if (completesAll) {
      return english
          ? 'Finish all rubrics ($totalProjects/$totalProjects)'
          : 'Finalizar todas las rúbricas ($totalProjects/$totalProjects)';
    }
    return english
        ? 'Submit and next pending ($completedAfterSubmit/$totalProjects)'
        : 'Enviar y siguiente pendiente ($completedAfterSubmit/$totalProjects)';
  }

  String? secondaryLabel({required bool english}) => hasPendingProjects
      ? english
          ? 'Submit and return to the list'
          : 'Enviar y volver a la lista'
      : null;
}

/// Returns the next still-pending assigned project in API order.
///
/// The project endpoint is the source of eligible assigned projects; global
/// completion counts come from the backend progress endpoint.
FairProjectModel? nextPendingRubricProject({
  required List<FairProjectModel> projects,
  required List<JuryEvaluationSummaryModel> evaluations,
  required String currentProjectId,
  required int expectedPendingCount,
}) {
  final submittedIds = evaluations
      .where((evaluation) => evaluation.submitted)
      .map((evaluation) => evaluation.projectId)
      .toSet();
  final pending = projects
      .where((project) =>
          project.status == 'APPROVED' &&
          project.id != currentProjectId &&
          !submittedIds.contains(project.id))
      .toList(growable: false);
  if (pending.length != expectedPendingCount) return null;
  return pending.firstOrNull;
}

/// Estado del formulario de rúbrica.
class RubricFormState {
  const RubricFormState({
    this.loading = true,
    this.saving = false,
    this.evaluation,
    this.answers = const {},
    this.levelIds = const {},
    this.errorMessage,
    this.successMessage,
  });

  final bool loading;
  final bool saving;
  final RubricEvaluationModel? evaluation;

  /// `criterionId → puntos elegidos`. Null es un nivel todavía sin elegir.
  final Map<String, double?> answers;

  /// Nivel del panel que corresponde a esos puntos, cuando el criterio lo trae.
  final Map<String, String?> levelIds;

  final String? errorMessage;
  final String? successMessage;

  bool get hasData => evaluation != null;
  bool get submitted => evaluation?.submitted ?? false;
  bool get locked => submitted || saving;
  bool get hasAnswers => answers.values.any((points) => points != null);
  int get totalCriteria => evaluation?.totalCriteria ?? 0;
  int get checkedCount =>
      answers.values.where((points) => (points ?? 0) > 0).length;

  int get gradedCount =>
      answers.values.where((points) => points != null).length;

  /// Cada criterio de matriz tiene un nivel. Una casilla antigua cuenta
  /// como respondida en cuanto tiene 0 o sus puntos completos.
  bool get allAnswered {
    final criteria =
        evaluation?.rubric.criteria ?? const <RubricCriterionModel>[];
    if (criteria.isEmpty) return false;
    return criteria.every((c) => answers[c.id] != null);
  }

  /// Solo se habilita "Finalizar" con cobertura total.
  bool get canFinalize => allAnswered && !locked;

  RubricFormState copyWith({
    bool? loading,
    bool? saving,
    RubricEvaluationModel? evaluation,
    Map<String, double?>? answers,
    Map<String, String?>? levelIds,
    String? errorMessage,
    String? successMessage,
    bool clearError = false,
    bool clearSuccess = false,
  }) =>
      RubricFormState(
        loading: loading ?? this.loading,
        saving: saving ?? this.saving,
        evaluation: evaluation ?? this.evaluation,
        answers: answers ?? this.answers,
        levelIds: levelIds ?? this.levelIds,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
        successMessage:
            clearSuccess ? null : (successMessage ?? this.successMessage),
      );
}

// voting_controller.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/models/jury_models.dart';
import '../../../../domain/repositories/jury_repository.dart';
import '../../data/jury_dependencies.dart'
    show alreadyVotedMessage, describeJuryError, juryRepositoryProvider;
import '../../../state/jury_state.dart';
import '../../progress/jury_progress_provider.dart' show juryProgressProvider;
import '../../../../../../core/feedback/app_haptics.dart' show AppHaptics;
import '../../../../../../core/analytics/app_analytics.dart' show AppAnalytics;
import 'voting_progress_calculator.dart'
    show calculateCategoryProgress, extractMyScores;

/// Controlador del estado de votación + proyectos votables de la feria.
class VotingFormController extends StateNotifier<VotingFormState> {
  VotingFormController(this._ref, this.fairId)
      : super(const VotingFormState()) {
    load();
  }

  final Ref _ref;
  final String fairId;
  Future<void>? _silentStatusRefresh;

  Future<List<FairProjectModel>> _fetchAllProjects(JuryRepository repo) async {
    final first = await repo.getFairProjects(fairId);
    if (first.totalPages <= 1) return first.items;

    final rest = await Future.wait([
      for (var page = 2; page <= first.totalPages; page++)
        repo.getFairProjects(fairId, page: page),
    ]);
    return [
      ...first.items,
      for (final p in rest) ...p.items,
    ];
  }

  Future<List<JuryEvaluationSummaryModel>> _fetchAllEvaluations(
    JuryRepository repo,
  ) async {
    final first = await repo.getMyEvaluations(
      fairId: fairId,
      page: 1,
      limit: 100,
    );
    if (first.totalPages <= 1) return first.items;

    final rest = await Future.wait([
      for (var page = 2; page <= first.totalPages; page++)
        repo.getMyEvaluations(fairId: fairId, page: page, limit: 100),
    ]);
    return [
      ...first.items,
      for (final e in rest) ...e.items,
    ];
  }

  Future<void> load() async {
    state = state.copyWith(
      loading: true,
      requiresStatusRefresh: true,
      clearError: true,
      evaluationsLoading: true,
    );
    final repo = _ref.read(juryRepositoryProvider);
    final VotingStatusModel status;
    try {
      status = await repo.getVotingStatus(fairId);
    } catch (e) {
      if (!mounted) return;
      final message = describeJuryError(e);
      // El estado del voto es lo que decide la pantalla. Si el servidor dice
      // que ya votó, no se pinta como un error de carga.
      if (message == alreadyVotedMessage) {
        state = _votedState();
        return;
      }
      state = state.copyWith(
        loading: false,
        evaluationsLoading: false,
        errorMessage: message,
      );
      return;
    }
    if (!mounted) return;

    var approvedProjects = const <FairProjectModel>[];
    var allEvals = const <JuryEvaluationSummaryModel>[];
    String? sideError;
    try {
      final allProjects = await _fetchAllProjects(repo);
      approvedProjects = allProjects
          .where((p) => p.status == 'APPROVED')
          .toList(growable: false);
    } catch (e) {
      sideError = describeJuryError(e);
    }
    if (!mounted) return;
    try {
      allEvals = await _fetchAllEvaluations(repo);
    } catch (e) {
      sideError ??= describeJuryError(e);
    }
    if (!mounted) return;

    final categoryProgress = calculateCategoryProgress(
      projects: approvedProjects,
      evaluations: allEvals,
      categories: status.categories,
    );
    // Si ya votó, la lista de proyectos no debe tapar el comprobante.
    final hideSideError = status.hasVoted ||
        sideError == null ||
        sideError == alreadyVotedMessage;

    state = state.copyWith(
      loading: false,
      requiresStatusRefresh: false,
      evaluationsLoading: false,
      scores: extractMyScores(allEvals),
      status: status,
      activeCategoryId: status.categories.isEmpty
          ? null
          : (status.categories.where((c) => !c.hasVoted).firstOrNull ??
                  status.categories.first)
              .id,
      projects: approvedProjects,
      categoryProgress: categoryProgress,
      clearError: hideSideError,
      errorMessage: hideSideError ? null : sideError,
    );
  }

  VotingFormState _votedState() {
    return state.copyWith(
      loading: false,
      evaluationsLoading: false,
      requiresStatusRefresh: false,
      status: state.status?.withCategoryVoted(state.activeCategoryId) ??
          VotingStatusModel(
            fairId: fairId,
            fairStatus: FairStatus.open,
            hasVoted: true,
          ),
      clearError: true,
    );
  }

  /// Reconciliación ligera tras una respuesta ambigua del voto.
  Future<void> refreshStatus({String? preserveMessage}) async {
    state = state.copyWith(
      loading: true,
      clearError: preserveMessage == null,
      errorMessage: preserveMessage,
      evaluationsLoading: true,
    );
    try {
      final repo = _ref.read(juryRepositoryProvider);
      final results = await Future.wait([
        repo.getVotingStatus(fairId),
        _fetchAllEvaluations(repo),
      ]);
      if (!mounted) return;

      final status = results[0] as VotingStatusModel;
      final allEvals = results[1] as List<JuryEvaluationSummaryModel>;

      final categoryProgress = calculateCategoryProgress(
        projects: state.projects,
        evaluations: allEvals,
        categories: status.categories,
      );

      state = state.copyWith(
        loading: false,
        status: status,
        requiresStatusRefresh: false,
        evaluationsLoading: false,
        scores: extractMyScores(allEvals),
        categoryProgress: categoryProgress,
        clearError: status.hasVoted && preserveMessage == null,
        errorMessage: status.hasVoted ? null : preserveMessage,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        loading: false,
        evaluationsLoading: false,
        requiresStatusRefresh: true,
        errorMessage: preserveMessage ?? describeJuryError(e),
      );
    }
  }

  /// Actualiza solo el estado del servidor, preservando la selección local.
  Future<void> refreshStatusSilently() async {
    if (state.submitting) return;
    final activeRefresh = _silentStatusRefresh;
    if (activeRefresh != null) return activeRefresh;

    final operation = _refreshStatusSilently();
    _silentStatusRefresh = operation;
    try {
      await operation;
    } finally {
      if (identical(_silentStatusRefresh, operation)) {
        _silentStatusRefresh = null;
      }
    }
  }

  Future<void> _refreshStatusSilently() async {
    try {
      final status = await _ref.read(juryRepositoryProvider).getVotingStatus(
            fairId,
          );
      if (!mounted || state.submitting) return;
      state = state.copyWith(
        status: status,
        requiresStatusRefresh: false,
        clearError: true,
      );
    } catch (error) {
      if (!mounted) return;
      final message = describeJuryError(error);
      if (message == alreadyVotedMessage) {
        state = _votedState();
        return;
      }
      state = state.copyWith(errorMessage: message);
    }
  }

  /// Cambia de categoría: solo entre las asignadas al jurado (excepción).
  void selectCategory(String categoryId) {
    if (state.submitting || !state.categories.any((c) => c.id == categoryId)) {
      return;
    }
    state = state.copyWith(
      activeCategoryId: categoryId,
      clearSelection: true,
      clearReceipt: true,
      clearError: true,
    );
  }

  void select(String projectId) {
    if (!state.canVote ||
        !state.visibleProjects.any((project) => project.id == projectId)) {
      return;
    }
    state = state.copyWith(selectedProjectId: projectId, clearError: true);
  }

  /// Idempotencia (regla 8): `submitting` bloquea el botón desde el primer tap
  /// y solo se rearma con un 2xx o un error no terminal.
  Future<bool> submit() async {
    final projectId = state.selectedProjectId;
    if (!state.canVote ||
        projectId == null ||
        !state.visibleProjects.any((project) => project.id == projectId)) {
      return false;
    }
    state = state.copyWith(submitting: true, clearError: true);
    try {
      final receipt =
          await _ref.read(juryRepositoryProvider).castVote(fairId, projectId);
      if (!mounted) return true;

      state = state.copyWith(
        submitting: false,
        receipt: receipt,
        status: state.status?.withCategoryVoted(state.activeCategoryId) ??
            VotingStatusModel(
              fairId: fairId,
              fairStatus: FairStatus.open,
              hasVoted: true,
            ),
        clearSelection: true,
      );
      _ref.invalidate(juryProgressProvider(fairId));
      AppAnalytics.event('jury_vote_cast');
      AppHaptics.success();
      return true;
    } catch (e) {
      if (!mounted) return false;
      final message = describeJuryError(e);
      if (message == alreadyVotedMessage) {
        state = _votedState().copyWith(submitting: false, clearSelection: true);
        await refreshStatus();
        return false;
      }
      state = state.copyWith(
        submitting: false,
        requiresStatusRefresh: true,
        errorMessage: message,
      );
      await refreshStatus(preserveMessage: message);
      return false;
    }
  }
}

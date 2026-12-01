import 'package:campusvote_flutter/features/jury/data/models/jury_models.dart';
import 'package:campusvote_flutter/features/jury/presentation/projects/widgets/fair_actions_bar.dart';
import 'package:campusvote_flutter/features/jury/presentation/state/rubric_state.dart';
import 'package:flutter_test/flutter_test.dart';

FairProjectModel _project(String id) => FairProjectModel(
      id: id,
      fairId: 'fair-1',
      name: id,
      description: '',
      status: 'APPROVED',
    );

VotingStatusModel _votingStatus({
  bool tieBreakerActive = false,
  bool hasVoted = false,
}) =>
    VotingStatusModel(
      fairId: 'fair-1',
      fairStatus: FairStatus.open,
      hasVoted: hasVoted,
      categories: [
        VotingCategory(
          id: 'category-1',
          name: 'Category',
          hasVoted: hasVoted,
          tieBreakerActive: tieBreakerActive,
        ),
      ],
    );

void main() {
  group('RubricSubmissionPlan', () {
    test('reports real global progress and submit actions', () {
      const plan = RubricSubmissionPlan(completedProjects: 2, totalProjects: 5);

      expect(plan.progressLabel(english: false), 'Evaluados: 2 / 5');
      expect(
        plan.primaryLabel(english: false),
        'Enviar y siguiente pendiente (3/5)',
      );
      expect(
        plan.secondaryLabel(english: false),
        'Enviar y volver a la lista',
      );
    });

    test('uses the finish-all action for the last pending rubric', () {
      const plan = RubricSubmissionPlan(completedProjects: 4, totalProjects: 5);

      expect(
        plan.primaryLabel(english: false),
        'Finalizar todas las rúbricas (5/5)',
      );
      expect(plan.secondaryLabel(english: false), isNull);
    });

    test(
        'selects the next pending project in API order, regardless of current order',
        () {
      final next = nextPendingRubricProject(
        projects: [_project('p3'), _project('p1'), _project('p2')],
        evaluations: [
          const JuryEvaluationSummaryModel(
            id: 'e1',
            fairId: 'fair-1',
            projectId: 'p1',
            submitted: true,
          ),
        ],
        currentProjectId: 'p2',
        expectedPendingCount: 1,
      );

      expect(next?.id, 'p3');
    });

    test('does not auto-select if candidates differ from backend pending count',
        () {
      final next = nextPendingRubricProject(
        projects: [_project('p1'), _project('p2')],
        evaluations: const [],
        currentProjectId: 'p3',
        expectedPendingCount: 1,
      );

      expect(next, isNull);
    });
  });

  group('fairCompletionAction', () {
    test('asks to verify tie state until the backend status is available', () {
      expect(
        fairCompletionAction(null),
        FairCompletionAction.verifyStatus,
      );
      expect(
        fairCompletionLabel(fairCompletionAction(null)),
        'Actualizar estado',
      );
    });

    test('offers the tie vote only for an active tie not yet voted', () {
      expect(
        fairCompletionAction(_votingStatus(tieBreakerActive: true)),
        FairCompletionAction.tieVote,
      );
      expect(
        fairCompletionLabel(
          fairCompletionAction(_votingStatus(tieBreakerActive: true)),
        ),
        'Ir a votación de desempate',
      );
      expect(
        fairCompletionAction(_votingStatus()),
        FairCompletionAction.progress,
      );
      expect(
        fairCompletionLabel(fairCompletionAction(_votingStatus())),
        'Ver progreso y resumen',
      );
      expect(
        fairCompletionAction(
          _votingStatus(tieBreakerActive: true, hasVoted: true),
        ),
        FairCompletionAction.progress,
      );
    });
  });
}

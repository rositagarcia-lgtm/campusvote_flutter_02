import 'package:flutter_test/flutter_test.dart';
import 'package:campusvote_flutter/features/jury/data/models/jury_models.dart';
import 'package:campusvote_flutter/features/jury/presentation/providers/jury_state.dart';

void main() {
  group('VotingFormState', () {
    const open = VotingStatusModel(
      fairId: 'fair-1',
      fairStatus: FairStatus.open,
      hasVoted: false,
      categories: [
        VotingCategory(
          id: 'cat-1',
          name: 'Tecnología',
          hasVoted: false,
          tieBreakerActive: true,
          tiedProjects: [
            TiedProjectModel(projectId: 'proj-1', projectName: 'Proyecto 1'),
            TiedProjectModel(projectId: 'proj-2', projectName: 'Proyecto 2'),
          ],
        ),
      ],
    );

    const project = FairProjectModel(
      id: 'proj-1',
      fairId: 'fair-1',
      name: 'Proyecto 1',
      description: '',
      status: 'APPROVED',
      categoryId: 'cat-1',
    );
    const project2 = FairProjectModel(
      id: 'proj-2',
      fairId: 'fair-1',
      name: 'Proyecto 2',
      description: '',
      status: 'APPROVED',
      categoryId: 'cat-1',
    );

    const completedProgress = CategoryRubricProgress(
      categoryId: 'cat-1',
      totalProjects: 2,
      completedRubrics: 2,
      pendingRubricProjectIds: [],
    );

    const baseState = VotingFormState(
      status: open,
      projects: [project, project2],
      evaluationsLoading: false,
      categoryProgress: {'cat-1': completedProgress},
      activeCategoryId: 'cat-1',
    );

    test(
        'permite votar solo con estado abierto confirmado y rúbricas completadas',
        () {
      expect(baseState.canVote, isTrue);
      expect(
        baseState
            .copyWith(
              status: const VotingStatusModel(
                fairId: 'fair-1',
                fairStatus: FairStatus.closed,
                hasVoted: false,
              ),
            )
            .canVote,
        isFalse,
      );
    });

    test('bloquea el voto mientras se envía o reconcilia el estado', () {
      expect(baseState.copyWith(submitting: true).canVote, isFalse);
      expect(
        baseState.copyWith(requiresStatusRefresh: true).canVote,
        isFalse,
      );
    });

    test('bloquea el voto mientras se cargan evaluaciones', () {
      expect(baseState.copyWith(evaluationsLoading: true).canVote, isFalse);
    });

    test('bloquea el voto si faltan rúbricas por completar', () {
      const pendingProgress = CategoryRubricProgress(
        categoryId: 'cat-1',
        totalProjects: 2,
        completedRubrics: 1,
        pendingRubricProjectIds: ['proj-2'],
      );
      expect(
        baseState
            .copyWith(categoryProgress: {'cat-1': pendingProgress}).canVote,
        isFalse,
      );
    });

    test('no permite emitir otro voto una vez confirmada la participación', () {
      const voted = VotingStatusModel(
        fairId: 'fair-1',
        fairStatus: FairStatus.open,
        hasVoted: true,
      );
      expect(baseState.copyWith(status: voted).hasVoted, isTrue);
      expect(baseState.copyWith(status: voted).canVote, isFalse);
    });

    test('bloquea el voto si no existe empate o faltan IDs empatados', () {
      expect(
        baseState
            .copyWith(
              status: open.withCategoryVoted('cat-1'),
            )
            .canVote,
        isFalse,
      );
      const noTie = VotingStatusModel(
        fairId: 'fair-1',
        fairStatus: FairStatus.open,
        hasVoted: false,
        categories: [
          VotingCategory(id: 'cat-1', name: 'Tecnología', hasVoted: false),
        ],
      );
      expect(baseState.copyWith(status: noTie).canVote, isFalse);
      expect(
        baseState
            .copyWith(
              status: const VotingStatusModel(
                fairId: 'fair-1',
                fairStatus: FairStatus.open,
                hasVoted: false,
                categories: [
                  VotingCategory(
                    id: 'cat-1',
                    name: 'Tecnología',
                    hasVoted: false,
                    tieBreakerActive: true,
                  ),
                ],
              ),
            )
            .visibleProjects,
        isEmpty,
      );
    });

    test('HEAD_TO_HEAD exige ambos proyectos empatados para habilitar el voto',
        () {
      final incompleteMatchup = baseState.copyWith(
        status: const VotingStatusModel(
          fairId: 'fair-1',
          fairStatus: FairStatus.open,
          hasVoted: false,
          categories: [
            VotingCategory(
              id: 'cat-1',
              name: 'Tecnología',
              mode: 'HEAD_TO_HEAD',
              hasVoted: false,
              tieBreakerActive: true,
              tiedProjects: [
                TiedProjectModel(
                  projectId: 'proj-1',
                  projectName: 'Proyecto 1',
                ),
              ],
            ),
          ],
        ),
      );

      expect(incompleteMatchup.visibleProjects, [project]);
      expect(incompleteMatchup.tieProjectsReady, isFalse);
      expect(incompleteMatchup.canVote, isFalse);
    });

    test('bloquea el voto si hay receipt', () {
      expect(
        baseState
            .copyWith(
                receipt:
                    const VoteReceiptModel(status: 'CAST', receiptCode: 'ABC'))
            .canVote,
        isFalse,
      );
    });
  });
}

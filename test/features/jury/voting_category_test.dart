import 'package:campusvote_flutter/features/jury/data/models/jury_models.dart';
import 'package:campusvote_flutter/features/jury/presentation/providers/jury_state.dart';
import 'package:flutter_test/flutter_test.dart';

FairProjectModel _project(String id, String category) =>
    FairProjectModel.fromJson({
      'id': id,
      'name': 'Proyecto $id',
      'status': 'APPROVED',
      'category': {'id': category, 'name': category},
    });

CategoryRubricProgress _progress(String categoryId,
        {int total = 1, int completed = 1}) =>
    CategoryRubricProgress(
      categoryId: categoryId,
      totalProjects: total,
      completedRubrics: completed,
      pendingRubricProjectIds: completed == total ? [] : ['pending'],
    );

Map<String, CategoryRubricProgress> _progressMap(String categoryId,
        {int total = 1, int completed = 1}) =>
    {categoryId: _progress(categoryId, total: total, completed: completed)};

void main() {
  final status = VotingStatusModel.fromJson({
    'fair_id': 'f1',
    'fair_status': 'OPEN',
    'voting_window': 'OPEN',
    'has_voted': false,
    'categories': [
      {
        'category_id': 'tec',
        'category_name': 'Tecnología',
        'has_voted': false,
        'tie_breaker_active': true,
        'tied_projects': [
          {'project_id': 'a', 'project_name': 'Proyecto a'},
          {'project_id': 'a2', 'project_name': 'Proyecto a2'},
        ],
      },
    ],
  });

  test('el jurado solo ve y vota proyectos de su categoría', () {
    final state = VotingFormState(
      loading: false,
      status: status,
      activeCategoryId: 'tec',
      projects: [
        _project('a', 'tec'),
        _project('a2', 'tec'),
        _project('not-tied', 'tec'),
        _project('b', 'cien'),
      ],
      evaluationsLoading: false,
      categoryProgress: _progressMap('tec', total: 3, completed: 3),
    );
    expect(state.visibleProjects.map((p) => p.id), ['a', 'a2']);
    expect(state.canVote, isTrue);
    expect(state.activeCategory!.name, 'Tecnología');
  });

  test('tras votar en su categoría ya no puede votar de nuevo', () {
    final voted = status.withCategoryVoted('tec');
    final state = VotingFormState(
      loading: false,
      status: voted,
      activeCategoryId: 'tec',
      evaluationsLoading: false,
      categoryProgress: _progressMap('tec'),
    );
    expect(voted.hasVoted, isTrue);
    expect(state.hasVoted, isTrue);
    expect(state.canVote, isFalse);
  });

  test('excepción con dos categorías: vota en cada una, solo en las asignadas',
      () {
    final two = VotingStatusModel.fromJson({
      'fair_id': 'f1',
      'fair_status': 'OPEN',
      'voting_window': 'OPEN',
      'categories': [
        {
          'category_id': 'tec',
          'category_name': 'Tecnología',
          'has_voted': false,
          'tie_breaker_active': true,
          'tied_projects': [
            {'project_id': 'a', 'project_name': 'Proyecto a'},
            {'project_id': 'a2', 'project_name': 'Proyecto a2'},
          ],
        },
        {
          'category_id': 'cien',
          'category_name': 'Ciencias',
          'has_voted': false,
          'tie_breaker_active': true,
          'tied_projects': [
            {'project_id': 'b', 'project_name': 'Proyecto b'},
            {'project_id': 'b2', 'project_name': 'Proyecto b2'},
          ],
        },
      ],
    });
    final afterFirst = two.withCategoryVoted('tec');

    final state = VotingFormState(
      loading: false,
      status: afterFirst,
      activeCategoryId: 'tec',
      projects: [
        _project('a', 'tec'),
        _project('a2', 'tec'),
        _project('b', 'cien'),
        _project('b2', 'cien'),
        _project('c', 'arte'),
      ],
      evaluationsLoading: false,
      categoryProgress: _progressMap('tec', total: 2),
    );
    expect(afterFirst.hasVoted, isFalse);
    expect(state.canVote, isFalse);
    expect(state.nextPendingCategory!.id, 'cien');
    // Nunca aparecen proyectos de una categoría no asignada.
    final inCiencias = VotingFormState(
      loading: false,
      status: afterFirst,
      activeCategoryId: 'cien',
      projects: state.projects,
      evaluationsLoading: false,
      categoryProgress: _progressMap('cien', total: 2, completed: 2),
    );
    expect(inCiencias.visibleProjects.map((p) => p.id), ['b', 'b2']);
    expect(inCiencias.canVote, isTrue);
  });
}

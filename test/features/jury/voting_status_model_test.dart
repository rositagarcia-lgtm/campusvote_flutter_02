import 'package:campusvote_flutter/features/jury/data/models/jury_models.dart';
import 'package:flutter_test/flutter_test.dart';

VotingStatusModel _status({String? window, bool voted = false}) =>
    VotingStatusModel.fromJson({
      'fair_id': 'f-1',
      'fair_status': 'OPEN',
      'has_voted': voted,
      if (window != null) 'voting_window': window,
      'starts_at': '2026-10-11T03:00:00.000Z',
      'ends_at': '2026-10-11T04:30:00.000Z',
    });

void main() {
  test('solo se puede votar con la ventana del servidor abierta', () {
    expect(_status(window: 'OPEN').canVote, isTrue);
    expect(_status(window: 'NOT_STARTED').canVote, isFalse);
    expect(_status(window: 'ENDED').canVote, isFalse);
    expect(_status(window: 'OPEN', voted: true).canVote, isFalse);
  });

  test('backend anterior sin ventana: decide solo por el estado', () {
    expect(_status().canVote, isTrue);
  });

  test('lee el horario de la feria', () {
    final s = _status(window: 'NOT_STARTED');
    expect(s.notStarted, isTrue);
    expect(s.startsAt!.isAtSameMomentAs(DateTime.utc(2026, 10, 11, 3)), isTrue);
  });

  test('aplica valores seguros por defecto al estado de categoría', () {
    final s = VotingStatusModel.fromJson({
      'fair_id': 'f1',
      'fair_status': 'OPEN',
      'categories': [
        {
          'category_id': 'cat-1',
          'category_name': 'Tecnología',
          'mode': null,
          'tie_breaker_active': null,
          'tied_projects': null,
        },
        {
          'category_id': 'cat-2',
          'mode': 12,
          'tie_breaker_active': 'true',
          'tied_projects': 'invalid',
        },
      ],
    });

    expect(s.categories[0].mode, 'STANDARD');
    expect(s.categories[0].tieBreakerActive, isFalse);
    expect(s.categories[0].tiedProjects, isEmpty);
    expect(s.categories[1].mode, 'STANDARD');
    expect(s.categories[1].tieBreakerActive, isFalse);
    expect(s.categories[1].tiedProjects, isEmpty);
  });

  test('parsea HEAD_TO_HEAD y tied_projects válidos', () {
    final s = VotingStatusModel.fromJson({
      'fair_id': 'f1',
      'fair_status': 'OPEN',
      'categories': [
        {
          'category_id': 'cat-1',
          'mode': 'HEAD_TO_HEAD',
          'tie_breaker_active': true,
          'tied_projects': [
            {
              'project_id': 'p1',
              'project_name': 'Grupo 1',
              'rubric_average': 4.5,
            },
            null,
          ],
        },
      ],
    });

    final category = s.categories.single;
    expect(category.isHeadToHead, isTrue);
    expect(category.tieBreakerActive, isTrue);
    expect(category.tiedProjects, hasLength(1));
    expect(category.tiedProjects.single.rubricAverage, 4.5);
  });
}

import 'dart:async';

import 'package:campusvote_flutter/features/auth/domain/repositories/auth_repository.dart';
import 'package:campusvote_flutter/features/auth/presentation/state/auth_controller.dart';
import 'package:campusvote_flutter/features/auth/presentation/state/auth_providers.dart';
import 'package:campusvote_flutter/features/jury/data/models/jury_models.dart';
import 'package:campusvote_flutter/features/jury/domain/repositories/jury_repository.dart';
import 'package:campusvote_flutter/features/jury/presentation/providers/data/jury_dependencies.dart';
import 'package:campusvote_flutter/features/jury/presentation/providers/fairs/jury_fair_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TwoPageAssignmentsRepo implements JuryRepository {
  @override
  Future<PaginatedResult<FairAssignmentModel>> getMyAssignments({
    int page = 1,
    int limit = 50,
  }) async {
    return PaginatedResult(
      items: [
        FairAssignmentModel.fromJson({
          'fair': {
            'id': 'f-$page',
            'organization_id': 'org-1',
            'name': 'Feria $page',
            'status': 'OPEN',
          },
        }),
      ],
      total: 51,
      page: page,
      limit: limit,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('el dashboard del jurado recorre todas las páginas', () async {
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(_PendingAuthRepository()),
      authControllerProvider.overrideWith((ref) {
        final controller = AuthController(ref);
        controller.patch(
          const AuthState(initializing: false, authenticated: true),
        );
        return controller;
      }),
      juryRepositoryProvider.overrideWithValue(_TwoPageAssignmentsRepo()),
    ]);
    addTearDown(container.dispose);

    final dashboard = await container.read(juryDashboardProvider.future);
    expect(dashboard.map((f) => f.fairId), ['f-1', 'f-2']);
  });
}

class _PendingAuthRepository implements AuthRepository {
  @override
  Future<bool> hasSession() => Completer<bool>().future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

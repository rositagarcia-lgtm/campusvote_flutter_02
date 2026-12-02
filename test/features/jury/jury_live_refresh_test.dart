import 'dart:async';

import 'package:campusvote_flutter/features/auth/domain/repositories/auth_repository.dart';
import 'package:campusvote_flutter/features/auth/presentation/state/auth_controller.dart';
import 'package:campusvote_flutter/features/auth/presentation/state/auth_providers.dart';
import 'package:campusvote_flutter/features/jury/data/models/jury_models.dart';
import 'package:campusvote_flutter/features/jury/domain/repositories/jury_repository.dart';
import 'package:campusvote_flutter/features/jury/presentation/providers/data/jury_dependencies.dart';
import 'package:campusvote_flutter/features/jury/presentation/providers/fairs/jury_fair_providers.dart';
import 'package:campusvote_flutter/features/jury/presentation/widgets/jury_live_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('el polling silencioso conserva la pantalla montada', (
    tester,
  ) async {
    var refreshes = 0;
    await tester.pumpWidget(MaterialApp(
      home: JuryLiveRefresh(
        interval: const Duration(seconds: 15),
        onRefresh: () async {
          refreshes++;
        },
        child: const Scaffold(body: Text('Ferias visibles')),
      ),
    ));
    await tester.pump();

    await tester.pump(const Duration(seconds: 15));

    expect(refreshes, 1);
    expect(find.text('Ferias visibles'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('pausa polling en segundo plano y refresca al reanudar', (
    tester,
  ) async {
    var refreshes = 0;
    await tester.pumpWidget(MaterialApp(
      home: JuryLiveRefresh(
        interval: const Duration(seconds: 15),
        onRefresh: () async {
          refreshes++;
        },
        child: const Scaffold(body: Text('Ferias visibles')),
      ),
    ));
    await tester.pump();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    await tester.pump(const Duration(seconds: 30));
    expect(refreshes, 0);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(refreshes, 1);
    await tester.pump(const Duration(seconds: 15));
    expect(refreshes, 2);
    expect(find.text('Ferias visibles'), findsOneWidget);
  });

  testWidgets('refresca exactamente al iniciar la feria', (tester) async {
    var refreshes = 0;
    final opensAt = DateTime.now().add(const Duration(seconds: 10));
    final fair = FairAssignmentModel.fromJson({
      'fair': {
        'id': 'f1',
        'name': 'Feria',
        'status': 'OPEN',
        'starts_at': opensAt.toIso8601String(),
        'registration_closes_at':
            DateTime.now().subtract(const Duration(days: 1)).toIso8601String(),
      },
    });

    expect(fair.startsAt, opensAt);
    expect(fair.registrationClosesAt, isNotNull);
    await tester.pumpWidget(MaterialApp(
      home: JuryLiveRefresh(
        deadlines: juryFairWindowDeadlines([fair]),
        interval: const Duration(minutes: 1),
        onRefresh: () async {
          refreshes++;
        },
        child: const Scaffold(body: Text('Feria en curso')),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 9));
    expect(refreshes, 0);

    await tester.pump(const Duration(seconds: 1));

    expect(refreshes, 1);
    expect(find.text('Feria en curso'), findsOneWidget);
  });

  test('reload de asignaciones conserva datos mientras consulta', () async {
    final repository = _DelayedAssignmentsRepository();
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(_PendingAuthRepository()),
      authControllerProvider.overrideWith((ref) {
        final controller = AuthController(ref);
        controller.patch(
          const AuthState(initializing: false, authenticated: true),
        );
        return controller;
      }),
      juryRepositoryProvider.overrideWithValue(repository),
    ]);
    addTearDown(container.dispose);

    final initial = await container.read(juryDashboardProvider.future);
    final reload = container.read(juryDashboardProvider.notifier).reload();

    expect(container.read(juryDashboardProvider).valueOrNull, same(initial));
    expect(container.read(juryDashboardProvider).isLoading, isFalse);

    repository.nextPage.complete(_assignments('Feria actualizada'));
    await reload;
    expect(
      container.read(juryDashboardProvider).valueOrNull?.single.name,
      'Feria actualizada',
    );
  });
}

PaginatedResult<FairAssignmentModel> _assignments(String name) =>
    PaginatedResult(
      items: [
        FairAssignmentModel.fromJson({
          'fair': {'id': 'f1', 'name': name, 'status': 'DRAFT'},
        }),
      ],
      total: 1,
      page: 1,
      limit: 50,
    );

class _DelayedAssignmentsRepository implements JuryRepository {
  final Completer<PaginatedResult<FairAssignmentModel>> nextPage = Completer();
  var calls = 0;

  @override
  Future<PaginatedResult<FairAssignmentModel>> getMyAssignments({
    int page = 1,
    int limit = 50,
  }) {
    calls++;
    return calls == 1
        ? Future.value(_assignments('Feria inicial'))
        : nextPage.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PendingAuthRepository implements AuthRepository {
  @override
  Future<bool> hasSession() => Completer<bool>().future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

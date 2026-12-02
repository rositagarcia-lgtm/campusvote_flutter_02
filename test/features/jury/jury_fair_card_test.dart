import 'package:campusvote_flutter/core/di/core_providers.dart';
import 'package:campusvote_flutter/core/storage/local_storage.dart';
import 'package:campusvote_flutter/core/theme/app_theme.dart';
import 'package:campusvote_flutter/features/jury/data/models/jury_models.dart';
import 'package:campusvote_flutter/features/jury/presentation/providers/jury_voting_status_provider.dart';
import 'package:campusvote_flutter/features/jury/presentation/widgets/jury_fair_card.dart';
import 'package:campusvote_flutter/features/jury/presentation/widgets/fair_phase_countdown.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const fairName =
      'Feria de Ciencia y Tecnología con un nombre largo para probar el ajuste';

  testWidgets('feria cerrada no muestra una acción y se adapta a cuatro anchos',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const fair = FairAssignmentModel(
      fairId: 'fair-closed',
      organizationId: 'org-1',
      name: fairName,
      description: 'Proyectos de innovación de la sede.',
      status: FairStatus.closed,
      siteName: 'Sede Norte con nombre institucional extendido',
    );

    for (final width in [320.0, 390.0, 430.0, 768.0]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      await tester.pumpWidget(_app(fair));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull, reason: 'ancho $width');
      expect(find.text(fairName), findsOneWidget);
      expect(find.text('TERMINÓ'), findsOneWidget);
      expect(find.text('Abrir feria'), findsNothing);
      expect(
          find.text('La feria terminó. Tus evaluaciones quedan registradas.'),
          findsOneWidget);
    }
  });

  testWidgets('asignación sin categorías explica que falta la asignación',
      (tester) async {
    const fair = FairAssignmentModel(
      fairId: 'fair-unassigned',
      organizationId: 'org-1',
      name: 'Feria pendiente',
      description: '',
      status: FairStatus.open,
      phase: JuryPhase.beforePreview,
      assignedCategoriesCount: 0,
    );

    await tester.pumpWidget(_app(fair));
    await tester.pumpAndSettle();

    expect(
      find.text('Pendiente de asignación de categoría por el organizador.'),
      findsOneWidget,
    );
    expect(
      find.text(
          'Verás los proyectos de tu categoría cuando cierre la inscripción.'),
      findsNothing,
    );
  });

  testWidgets('feria abierta ofrece una sola acción que navega al detalle',
      (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);

    const fair = FairAssignmentModel(
      fairId: 'fair-open',
      organizationId: 'org-1',
      name: fairName,
      description: 'Proyectos de innovación de la sede.',
      status: FairStatus.open,
      siteName: 'Sede Norte',
    );
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: FairCard(fair: fair),
            ),
          ),
        ),
        GoRoute(
          path: '/jury/fair/:fairId',
          builder: (_, __) => const Scaffold(body: Text('Detalle de feria')),
        ),
      ],
    );
    addTearDown(router.dispose);

    // El punto «en vivo» late sin fin; con animaciones reducidas queda quieto
    // y pumpAndSettle puede terminar.
    final storage = await _storage();
    await tester.pumpWidget(ProviderScope(
      overrides: [localStorageProvider.overrideWithValue(storage)],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Abrir feria'), findsOneWidget);
    await tester.tap(find.text('Abrir feria'));
    await tester.pumpAndSettle();
    expect(find.text('Detalle de feria'), findsOneWidget);
  });

  testWidgets('actualiza la fase automáticamente al llegar la hora de apertura',
      (tester) async {
    var statusRequests = 0;
    final opensAt = DateTime.now().add(const Duration(seconds: 2));
    const status = VotingStatusModel(
      fairId: 'fair-preview',
      fairStatus: FairStatus.open,
      hasVoted: false,
    );
    final storage = await _storage();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        localStorageProvider.overrideWithValue(storage),
        juryVotingStatusProvider('fair-preview').overrideWith((ref) async {
          statusRequests++;
          return status;
        }),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Column(
            children: [
              FairPhaseCountdown(
                fair: FairAssignmentModel(
                  fairId: 'fair-preview',
                  organizationId: 'org-1',
                  name: 'Feria',
                  description: '',
                  status: FairStatus.open,
                  phase: JuryPhase.preview,
                  startsAt: opensAt,
                ),
              ),
              Consumer(
                builder: (context, ref, _) {
                  ref.watch(juryVotingStatusProvider('fair-preview'));
                  return const SizedBox.shrink();
                },
              ),
            ],
          ),
        ),
      ),
    ));
    await tester.pump();
    expect(statusRequests, 1);

    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(statusRequests, 2);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Widget _app(FairAssignmentModel fair) {
  return FutureBuilder<LocalStorage>(
    future: _storage(),
    builder: (context, snap) {
      final storage = snap.data;
      if (storage == null) {
        return const MaterialApp(home: SizedBox.shrink());
      }
      return ProviderScope(
        overrides: [localStorageProvider.overrideWithValue(storage)],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: FairCard(fair: fair),
            ),
          ),
        ),
      );
    },
  );
}

Future<LocalStorage> _storage() async {
  SharedPreferences.setMockInitialValues({});
  return LocalStorage.create();
}

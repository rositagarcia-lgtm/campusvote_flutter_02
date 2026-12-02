import 'package:campusvote_flutter/core/di/core_providers.dart';
import 'package:campusvote_flutter/core/storage/local_storage.dart';
import 'package:campusvote_flutter/core/theme/app_theme.dart';
import 'package:campusvote_flutter/features/jury/data/models/jury_models.dart';
import 'package:campusvote_flutter/features/jury/data/datasources/jury_remote_datasource.dart';
import 'package:campusvote_flutter/features/jury/domain/repositories/jury_repository.dart';
import 'package:campusvote_flutter/features/jury/presentation/head_to_head/head_to_head_evaluation_page.dart';
import 'package:campusvote_flutter/features/jury/presentation/providers/jury_providers.dart';
import 'package:campusvote_flutter/features/jury/presentation/widgets/rubric_availability_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('retries both rubrics automatically when the fair opens',
      (tester) async {
    final opensAt = DateTime.now().add(const Duration(seconds: 30));
    final repository = _DuelRepository(opensAt: opensAt);
    await _pumpDuel(
      tester,
      repository,
      assignment: FairAssignmentModel(
        fairId: 'fair-1',
        organizationId: 'org-1',
        name: 'Feria',
        description: '',
        status: FairStatus.open,
        startsAt: opensAt,
      ),
    );

    expect(find.text('No se pudo cargar la rúbrica'), findsOneWidget);
    expect(
      tester
          .widget<RubricAvailabilityRefresh>(
            find.byType(RubricAvailabilityRefresh),
          )
          .opensAt,
      opensAt,
    );
    expect(repository.rubricRequests, 2);

    await tester.pump(const Duration(seconds: 34));
    await tester.pumpAndSettle();

    expect(repository.rubricRequests, 4);
    expect(find.text('Criterio Grupo 1'), findsOneWidget);
    expect(find.text('Criterio Grupo 2'), findsNothing);
  });

  testWidgets('renders the versus scoreboard and switches mobile checklists',
      (tester) async {
    final repository = _DuelRepository();
    await _pumpDuel(tester, repository);

    expect(find.text('VS'), findsOneWidget);
    // El nuevo diseño usa un badge circular "VS" con constraints 44x44
    expect(find.byWidgetPredicate((widget) => widget is Container &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).shape == BoxShape.circle &&
        widget.constraints?.maxWidth == 44 &&
        widget.constraints?.maxHeight == 44),
        findsOneWidget);
    expect(find.text('Criterio Grupo 1'), findsOneWidget);
    expect(find.text('Criterio Grupo 2'), findsNothing);

    await tester.tap(find.text('Grupo 2 (0/1)'));
    await tester.pumpAndSettle();
    expect(find.text('Criterio Grupo 2'), findsOneWidget);
    expect(find.text('Criterio Grupo 1'), findsNothing);

    await tester.tap(find.text('Criterio Grupo 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grupo 1 (0/1)'));
    await tester.pumpAndSettle();
    expect(find.text('Grupo 2 (1/1)'), findsOneWidget);

    await tester.tap(find.text('Grupo 2 (1/1)'));
    await tester.pumpAndSettle();
    expect(find.text('Criterio Grupo 2'), findsOneWidget);
  });

  testWidgets('shows both rubric checklists side by side on wide screens',
      (tester) async {
    await _pumpDuel(
      tester,
      _DuelRepository(),
      size: const Size(1024, 800),
    );

    expect(find.text('Criterio Grupo 1'), findsOneWidget);
    expect(find.text('Criterio Grupo 2'), findsOneWidget);
    expect(find.byType(SegmentedButton<int>), findsNothing);
  });

  testWidgets('submits both rubrics and shows the no-tie summary',
      (tester) async {
    final repository = _DuelRepository();
    await _pumpDuel(tester, repository);

    await _markBothGroups(tester);
    await _confirmDuelSubmission(tester);
    await tester.pumpAndSettle();

    expect(repository.finalizedProjects,
        unorderedEquals(['project-1', 'project-2']));
    // Nuevo mensaje: "Duelo finalizado — Definido por rúbrica"
    expect(find.textContaining('Duelo finalizado'), findsOneWidget);
    expect(find.text('Volver a la feria'), findsOneWidget);
  });

  testWidgets('keeps checks and retries only the rubric that failed',
      (tester) async {
    final repository = _DuelRepository(failProjectIdOnce: 'project-2');
    await _pumpDuel(tester, repository);

    await _markBothGroups(tester);
    await _confirmDuelSubmission(tester);
    await tester.pumpAndSettle();

    expect(find.text('No se pudo completar la operación.'), findsOneWidget);
    expect(find.text('Grupo 2 (1/1)'), findsOneWidget);

    await _confirmDuelSubmission(tester);
    await tester.pumpAndSettle();

    expect(
      repository.finalizedProjects.where((id) => id == 'project-1'),
      hasLength(1),
    );
    expect(
      repository.finalizedProjects.where((id) => id == 'project-2'),
      hasLength(1),
    );
    // Nuevo mensaje: "Duelo finalizado — Definido por rúbrica"
    expect(find.textContaining('Duelo finalizado'), findsOneWidget);
  });
}

Future<void> _pumpDuel(
  WidgetTester tester,
  _DuelRepository repository, {
  Size size = const Size(390, 844),
  FairAssignmentModel? assignment,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});
  final storage = await LocalStorage.create();

  final router = GoRouter(
    initialLocation: '/duel',
    routes: [
      GoRoute(
        path: '/duel',
        builder: (_, __) => const HeadToHeadEvaluationPage(
          fairId: 'fair-1',
          categoryId: 'category-1',
        ),
      ),
      GoRoute(
        path: '/jury/fair/fair-1',
        builder: (_, __) => const Scaffold(body: Text('FAIR PROJECTS')),
      ),
      GoRoute(
        path: '/jury/fair/fair-1/vote',
        builder: (_, __) => const Scaffold(body: Text('TIE VOTE')),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        localStorageProvider.overrideWithValue(storage),
        juryRepositoryProvider.overrideWithValue(repository),
        juryFairAssignmentProvider('fair-1').overrideWith((ref) => assignment),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light(),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _markBothGroups(WidgetTester tester) async {
  await tester.tap(find.text('Criterio Grupo 1'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Grupo 2 (0/1)'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Criterio Grupo 2'));
  await tester.pumpAndSettle();
  expect(
    find.text('Finalizar duelo y enviar rúbricas (2/2)'),
    findsOneWidget,
  );
}

Future<void> _confirmDuelSubmission(WidgetTester tester) async {
  await tester.tap(find.text('Finalizar duelo y enviar rúbricas (2/2)'));
  await tester.pumpAndSettle();
  // El modal ahora usa "Confirmar envío" como texto del botón principal
  await tester.tap(find.widgetWithText(FilledButton, 'Confirmar envío'));
  await tester.pumpAndSettle();
}

class _DuelRepository implements JuryRepository {
  _DuelRepository({this.failProjectIdOnce, this.opensAt});

  final String? failProjectIdOnce;
  final DateTime? opensAt;
  bool _failedOnce = false;
  int rubricRequests = 0;
  final _rejectedBeforeOpening = <String>{};
  final finalizedProjects = <String>[];
  final _projects = const [
    FairProjectModel(
      id: 'project-1',
      fairId: 'fair-1',
      name: 'Proyecto Uno',
      description: '',
      status: 'APPROVED',
      categoryId: 'category-1',
    ),
    FairProjectModel(
      id: 'project-2',
      fairId: 'fair-1',
      name: 'Proyecto Dos',
      description: '',
      status: 'APPROVED',
      categoryId: 'category-1',
    ),
  ];

  RubricEvaluationModel _evaluation(
    String projectId, {
    bool submitted = false,
    Map<String, double?> answers = const {},
  }) {
    final criterionId = 'criterion-$projectId';
    final points = answers[criterionId];
    return RubricEvaluationModel(
      fairId: 'fair-1',
      projectId: projectId,
      projectName: projectId == 'project-1' ? 'Proyecto Uno' : 'Proyecto Dos',
      rubric: RubricModel(
        id: 'rubric-$projectId',
        name: 'Rúbrica',
        criteria: [
          RubricCriterionModel(
            id: criterionId,
            name:
                'Criterio ${projectId == 'project-1' ? 'Grupo 1' : 'Grupo 2'}',
            position: 1,
            points: 20,
          ),
        ],
      ),
      submitted: submitted,
      score: submitted ? points : null,
      responses: points == null
          ? const []
          : [
              RubricResponseModel(
                criterionId: criterionId,
                checked: points > 0,
                awardedPoints: points,
              ),
            ],
    );
  }

  @override
  Future<PaginatedResult<FairProjectModel>> getFairProjects(
    String fairId, {
    int page = 1,
    int limit = 20,
    String? search,
  }) async =>
      PaginatedResult(
        items: _projects,
        total: _projects.length,
        page: page,
        limit: limit,
      );

  @override
  Future<RubricEvaluationModel> getProjectRubric(
    String fairId,
    String projectId,
  ) async {
    rubricRequests++;
    if (opensAt != null && _rejectedBeforeOpening.add(projectId)) {
      throw const JuryApiException(
        'Aún no es el momento. Espera a que la feria empiece.',
        statusCode: 409,
      );
    }
    return _evaluation(projectId);
  }

  @override
  Future<RubricEvaluationModel> saveProjectRubric(
    String fairId,
    String projectId, {
    required Map<String, double?> answers,
    Map<String, String?> levelIds = const {},
    required bool finalize,
  }) async {
    if (finalize && projectId == failProjectIdOnce && !_failedOnce) {
      _failedOnce = true;
      throw StateError('temporary network failure');
    }
    if (finalize) finalizedProjects.add(projectId);
    return _evaluation(projectId, submitted: finalize, answers: answers);
  }

  @override
  Future<VotingStatusModel> getVotingStatus(String fairId) async =>
      const VotingStatusModel(
        fairId: 'fair-1',
        fairStatus: FairStatus.open,
        hasVoted: false,
        categories: [
          VotingCategory(
            id: 'category-1',
            name: 'Duelo',
            mode: 'HEAD_TO_HEAD',
            hasVoted: false,
          ),
        ],
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

import 'package:campusvote_flutter/core/di/core_providers.dart';
import 'package:campusvote_flutter/core/storage/local_storage.dart';
import 'package:campusvote_flutter/core/theme/app_theme.dart';
import 'package:campusvote_flutter/features/jury/data/models/jury_models.dart';
import 'package:campusvote_flutter/features/jury/domain/repositories/jury_repository.dart';
import 'package:campusvote_flutter/features/jury/presentation/pages/jury_project_detail_page.dart';
import 'package:campusvote_flutter/features/jury/presentation/providers/data/jury_dependencies.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('muestra proyecto asignado, rúbrica y estado anónimo del voto',
      (tester) async {
    await _pumpDetail(tester);

    expect(find.text('Robot solar'), findsOneWidget);
    expect(find.text('Stand A-01'), findsOneWidget);
    expect(find.text('Tu rúbrica'), findsOneWidget);
    expect(find.text('Voto de tu categoría'), findsOneWidget);
    expect(find.text('Emitido'), findsOneWidget);
    expect(find.textContaining('El voto es anónimo'), findsOneWidget);
    expect(find.text('Ir al desempate de tu categoría'), findsNothing);
    expect(
        find.textContaining('Por ahora no hay empate activo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'muestra el acceso al voto solo con empate activo en su categoría',
      (tester) async {
    await _pumpDetail(tester, tieBreakerActive: true);

    expect(find.text('Ir al desempate de tu categoría'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpDetail(
  WidgetTester tester, {
  bool tieBreakerActive = false,
}) async {
  await tester.binding.setSurfaceSize(const Size(400, 1100));
  addTearDown(() async => tester.binding.setSurfaceSize(null));
  SharedPreferences.setMockInitialValues({});
  final storage = await LocalStorage.create();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      juryRepositoryProvider.overrideWithValue(
        _Repository(tieBreakerActive: tieBreakerActive),
      ),
      localStorageProvider.overrideWithValue(storage),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: const JuryProjectDetailPage(fairId: 'f1', projectId: 'p1'),
    ),
  ));
  await tester.pumpAndSettle();
}

class _Repository implements JuryRepository {
  _Repository({this.tieBreakerActive = false});

  final bool tieBreakerActive;

  @override
  Future<PaginatedResult<FairProjectModel>> getFairProjects(
    String fairId, {
    int page = 1,
    int limit = 100,
    String? search,
  }) async =>
      const PaginatedResult(
        items: [
          FairProjectModel(
            id: 'p1',
            fairId: 'f1',
            name: 'Robot solar',
            description: 'Convierte luz en energía.',
            status: 'APPROVED',
            categoryId: 'c1',
            categoryName: 'Robótica',
            standCode: 'A-01',
          )
        ],
        total: 1,
        page: 1,
        limit: 100,
      );

  @override
  Future<PaginatedResult<JuryEvaluationSummaryModel>> getMyEvaluations({
    int page = 1,
    int limit = 50,
    String? fairId,
  }) async =>
      const PaginatedResult(
        items: [
          JuryEvaluationSummaryModel(
            id: 'e1',
            fairId: 'f1',
            projectId: 'p1',
            submitted: true,
            checkedCount: 3,
            criteriaCount: 4,
          )
        ],
        total: 1,
        page: 1,
        limit: 50,
      );

  @override
  Future<JuryProgressModel> getMyProgress(String fairId) async =>
      const JuryProgressModel(
        fairId: 'f1',
        totalProjects: 1,
        completedProjects: 1,
        pendingProjects: 0,
        progressPercentage: 100,
        hasVoted: true,
        fairStatus: FairStatus.open,
        declaration: JuryDeclarationModel(
          id: 'd1',
          fairId: 'f1',
          statement: 'Declaro imparcialidad',
        ),
      );

  @override
  Future<VotingStatusModel> getVotingStatus(String fairId) async =>
      VotingStatusModel(
        fairId: 'f1',
        fairStatus: FairStatus.open,
        hasVoted: true,
        categories: [
          VotingCategory(
            id: 'c1',
            name: 'Robótica',
            hasVoted: !tieBreakerActive,
            tieBreakerActive: tieBreakerActive,
            tiedProjects: tieBreakerActive
                ? const [
                    TiedProjectModel(
                      projectId: 'p1',
                      projectName: 'Robot solar',
                      rubricAverage: 18,
                    ),
                    TiedProjectModel(
                      projectId: 'p2',
                      projectName: 'Dron solar',
                      rubricAverage: 18,
                    ),
                  ]
                : const [],
          ),
        ],
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

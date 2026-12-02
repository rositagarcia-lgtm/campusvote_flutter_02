import 'package:campusvote_flutter/core/di/core_providers.dart';
import 'package:campusvote_flutter/core/storage/local_storage.dart';
import 'package:campusvote_flutter/core/theme/app_theme.dart';
import 'package:campusvote_flutter/features/fair_results/data/published_results_repository.dart';
import 'package:campusvote_flutter/features/fair_results/domain/published_results.dart';
import 'package:campusvote_flutter/features/fair_results/presentation/published_results_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:campusvote_flutter/core/theme/app_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _json = {
  'fair': {'id': 'f1', 'name': 'Feria de Ciencia 2026'},
  'published_at': '2026-10-14T12:00:00Z',
  'categories': [
    {
      'category_name': 'Robótica',
      'podium': [
        {'position': 2, 'project_id': 'b', 'project_name': 'Dron'},
        {'position': 1, 'project_id': 'a', 'project_name': 'Brazo Robótico'},
        {
          'position': 3,
          'project_id': 'c',
          'project_name': 'Carrito',
          'is_mine': true
        },
      ],
    },
    {'category_name': 'Arte', 'podium': []},
  ],
  'audience_favorite': {'project_id': 'x', 'project_name': 'Huerto'},
  'my_projects': [
    {'project_name': 'Carrito', 'category_name': 'Robótica', 'position': 3},
  ],
};

final _tieJson = {
  'fair': {'id': 'f2', 'name': 'Feria de Arte 2026'},
  'published_at': '2026-10-15T12:00:00Z',
  'categories': [
    {
      'category_name': 'Diseño',
      'tie_unresolved': true,
      'podium': [
        {'position': 1, 'project_id': 'a', 'project_name': 'Alfa'},
        {'position': 1, 'project_id': 'b', 'project_name': 'Beta'},
        {'position': 2, 'project_id': 'c', 'project_name': 'Gamma'},
      ],
    },
  ],
};

const _rule =
    'Gana el proyecto con mayor promedio de rúbrica (/20) de cada categoría; en caso de empate, lo decide el voto del jurado.';
const _tieStatus = 'Empate en 1.º puesto — Pendiente de voto de desempate';

Future<void> _pumpResultsPage(
  WidgetTester tester, {
  required String fairId,
  required PublishedResults results,
}) async {
  SharedPreferences.setMockInitialValues({});
  final storage = await LocalStorage.create();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      localStorageProvider.overrideWithValue(storage),
      publishedResultsProvider(fairId).overrideWith((_) async => results),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      home: PublishedResultsPage(fairId: fairId),
    ),
  ));
}

void main() {
  test('lee el podio ordenado y el puesto propio', () {
    final r = PublishedResults.fromJson(_json);
    expect(r.categories.first.podium.map((p) => p.position), [1, 2, 3]);
    expect(r.categories.first.winner?.projectName, 'Brazo Robótico');
    expect(r.categories.last.winner, isNull);
    expect(r.audienceFavorite, 'Huerto');
    expect(r.myProjects.single.position, 3);
  });

  test('un empate en el puesto 1 no tiene ganador', () {
    final r = PublishedResults.fromJson(_tieJson);
    final category = r.categories.single;
    expect(category.hasTieForFirst, isTrue);
    expect(category.winner, isNull);
  });

  test('tie_unresolved invalida un primer puesto único', () {
    final category = CategoryPodium.fromJson({
      'category_name': 'Diseño',
      'tie_unresolved': true,
      'podium': [
        {'position': 1, 'project_id': 'a', 'project_name': 'Alfa'},
      ],
    });
    expect(category.hasTieForFirst, isTrue);
    expect(category.winner, isNull);
  });

  testWidgets('un empate sin desempate no muestra corona ni un ganador',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1400));
    addTearDown(() async => tester.binding.setSurfaceSize(null));
    await _pumpResultsPage(
      tester,
      fairId: 'f2',
      results: PublishedResults.fromJson(_tieJson),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(PhosphorIconsFill.crownSimple), findsNothing);
    expect(find.text('1'), findsNothing);
    expect(find.text(_tieStatus), findsOneWidget);
    expect(find.text('Alfa'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
    expect(find.text(_rule), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('muestra ganador, puestos, el proyecto propio y el favorito',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 1400));
    addTearDown(() async => tester.binding.setSurfaceSize(null));
    await _pumpResultsPage(
      tester,
      fairId: 'f1',
      results: PublishedResults.fromJson(_json),
    );
    await tester.pumpAndSettle();
    expect(find.text('Brazo Robótico'), findsOneWidget);
    // El ganador sube al centro del podio con la corona.
    expect(find.byIcon(PhosphorIconsFill.crownSimple), findsOneWidget);
    expect(find.textContaining('3.° puesto de Robótica'), findsOneWidget);
    expect(find.text(_tieStatus), findsOneWidget);
    expect(find.text('Huerto'), findsOneWidget);
    expect(find.text(_rule), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

// fair_project_filter.dart

import '../../data/models/jury_models.dart';

/// Filtros locales de la lista de proyectos.
///
/// El estado real de una rúbrica lo dice la API (`submitted`); este enum solo
/// agrupa la lista ya traída, sin volver a preguntar al backend.
enum FairProjectFilter {
  all('Todos'),
  pending('Pendientes'),
  completed('Evaluados');

  const FairProjectFilter(this.label);

  /// Etiqueta del filtro, corta para la barra segmentada.
  final String label;
}

/// Categoría que el jurado puede revisar. Un jurado puede tener varias.
class ReviewCategoryOption {
  const ReviewCategoryOption({
    required this.id,
    required this.name,
    required this.headToHead,
  });

  final String id;
  final String name;
  final bool headToHead;
}

/// Categorías asignadas. Si el estado de votación aún no llega, salen de los proyectos.
List<ReviewCategoryOption> reviewCategoryOptions({
  required List<VotingCategory> categories,
  required List<FairProjectModel> projects,
}) {
  if (categories.isNotEmpty) {
    return [
      for (final category in categories)
        if (category.id.isNotEmpty)
          ReviewCategoryOption(
            id: category.id,
            name: category.name,
            headToHead: category.isHeadToHead,
          ),
    ];
  }
  final names = <String, String>{};
  for (final project in projects) {
    final id = project.categoryId;
    if (id == null || id.isEmpty) continue;
    final name = project.categoryName?.trim();
    names.putIfAbsent(
      id,
      () => name == null || name.isEmpty ? 'Categoría' : name,
    );
  }
  return [
    for (final entry in names.entries)
      ReviewCategoryOption(id: entry.key, name: entry.value, headToHead: false),
  ];
}

/// Conserva la categoría elegida. Si ya no existe, vuelve a la primera.
ReviewCategoryOption? selectedReviewCategory(
  List<ReviewCategoryOption> options,
  String? selectedId,
) {
  if (options.isEmpty) return null;
  for (final option in options) {
    if (option.id == selectedId) return option;
  }
  return options.first;
}

/// Proyectos de una categoría. Sin categoría elegida, devuelve la lista completa.
List<FairProjectModel> projectsOfCategory({
  required List<FairProjectModel> projects,
  required String? categoryId,
}) {
  if (categoryId == null) return projects;
  return projects
      .where((project) => project.categoryId == categoryId)
      .toList(growable: false);
}

/// Keeps head-to-head projects out of the standard, per-project evaluation list.
List<FairProjectModel> projectsOutsideHeadToHeadCategory({
  required List<FairProjectModel> projects,
  required String? headToHeadCategoryId,
}) {
  if (headToHeadCategoryId == null) return projects;
  return projects
      .where((project) => project.categoryId != headToHeadCategoryId)
      .toList(growable: false);
}

/// Qué proyectos entran en cada filtro.
///
/// `submittedIds` sale de `myEvaluationsProvider`; mientras ese endpoint no ha
/// respondido, la lista se muestra completa en vez de ocultarse.
List<FairProjectModel> filterFairProjects({
  required List<FairProjectModel> projects,
  required FairProjectFilter filter,
  required Set<String> submittedIds,
}) {
  if (filter == FairProjectFilter.all) return projects;
  final keep = filter == FairProjectFilter.completed;
  return projects
      .where((project) => submittedIds.contains(project.id) == keep)
      .toList(growable: false);
}

/// Proyectos ya evaluados según [submittedIds].
int countEvaluatedProjects({
  required List<FairProjectModel> projects,
  required Set<String> submittedIds,
}) =>
    projects.where((project) => submittedIds.contains(project.id)).length;

/// Nombre de la feria a la que pertenece [fairId].
///
/// El backend devuelve las asignaciones del jurado, así que el nombre sale de
/// ahí y no de un texto fijo en la interfaz. Devuelve `null` si la asignación
/// aún no ha llegado, para que la cabecera pueda mostrar su texto por defecto.
String? fairNameForFairId({
  required Iterable<FairAssignmentModel> assignments,
  required String fairId,
}) {
  for (final assignment in assignments) {
    if (assignment.fairId == fairId) return assignment.name;
  }
  return null;
}

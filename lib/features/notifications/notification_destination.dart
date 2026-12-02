import '../auth/domain/entities/auth_role.dart';

/// A dónde lleva un aviso al tocarlo.
///
/// Una feria cerrada no abre sus proyectos: el aviso dice que ya cerró.
/// Los resultados publicados van al podio.
String? notificationPath({
  required String kind,
  required String? role,
  String? fairId,
  String? projectId,
  bool fairClosed = false,
}) {
  final fair = fairId?.trim() ?? '';
  final project = projectId?.trim() ?? '';
  if (kind == 'RESULTS_PUBLISHED' && fair.isNotEmpty) {
    return '/resultados/${Uri.encodeComponent(fair)}';
  }
  if (fairClosed && fair.isNotEmpty) return '/feria-cerrada';
  if (role == AuthRole.student && project.isNotEmpty &&
      (kind == 'RATING_RECEIVED' || kind == 'PROJECT_REVIEWED' || kind == 'PROJECT_COMMENTED')) {
    final query = fair.isEmpty ? '' : '?fair=${Uri.encodeComponent(fair)}';
    return '/teaching/projects/${Uri.encodeComponent(project)}$query';
  }
  if (fair.isEmpty) return null;
  if (role == AuthRole.student) {
    return '/teaching/explore/${Uri.encodeComponent(fair)}';
  }
  if (AuthRole.usesJuryPanel(role)) {
    return '/jury/fair/${Uri.encodeComponent(fair)}';
  }
  return null;
}

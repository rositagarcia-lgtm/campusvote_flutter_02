import 'package:flutter/material.dart';

import '../../../../../core/theme/app_dimensions.dart';
import '../../../../../core/theme/app_icons.dart';
import '../../../../../core/widgets/app_error_view.dart';
import '../../../../../core/widgets/app_loader.dart';
import '../../../../../core/widgets/app_status_chip.dart';
import '../../../../settings/presentation/settings_copy.dart';
import '../../../data/models/jury_models.dart';
import '../../providers/forms/jury_rubric_provider.dart';
import '../../state/rubric_state.dart';
import '../../widgets/rubric_matrix_view.dart';

/// Panel de rúbrica para el duelo 1 vs 1.
/// - Header con nombre del grupo y chip compacto de estado (Enviada/Listo/Pendiente).
/// - Sin banners verdes apilados: máximo un mensaje de error o éxito si procede.
/// - Área de lectura maximizada para la matriz de criterios.
class HeadToHeadRubricPanel extends StatelessWidget {
  const HeadToHeadRubricPanel({
    super.key,
    required this.group,
    required this.project,
    required this.state,
    required this.controller,
  });

  final int group;
  final FairProjectModel project;
  final RubricFormState state;
  final RubricFormController controller;

  @override
  Widget build(BuildContext context) {
    final copy = SettingsCopy.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.m),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header: Grupo + nombre + chip de estado
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${copy.isEnglish ? 'Group' : 'Grupo'} ${group + 1}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        project.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s),
                _HeaderStatusChip(state: state),
              ],
            ),
            const SizedBox(height: AppSpacing.m),
            // Mensajes de error/éxito (uno solo a la vez)
            if (state.errorMessage != null)
              _InlineNotice(
                message: state.errorMessage!,
                tone: AppTone.danger,
                icon: PhosphorIconsRegular.warningCircle,
              )
            else if (state.successMessage != null)
              _InlineNotice(
                message: state.successMessage!,
                tone: AppTone.success,
                icon: PhosphorIconsRegular.checkCircle,
              ),
            // Contenido: loader / error / matriz
            if (state.loading)
              const Center(child: AppLoader())
            else if (!state.hasData)
              AppErrorView(
                message: copy.t('No se pudo cargar la rúbrica'),
                onRetry: controller.load,
              )
            else
              RubricMatrixView(state: state, controller: controller),
          ],
        ),
      ),
    );
  }
}

/// Chip compacto en el header: Enviada (lock) / Listo / Pendiente.
class _HeaderStatusChip extends StatelessWidget {
  const _HeaderStatusChip({required this.state});

  final RubricFormState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final copy = SettingsCopy.of(context);

    late final Color bgColor;
    late final Color fgColor;
    late final IconData icon;
    late final String label;

    if (state.submitted) {
      bgColor = const Color(0xFF059669).withValues(alpha: 0.12);
      fgColor = const Color(0xFF059669);
      icon = Icons.lock_outline_rounded;
      label = copy.isEnglish ? 'Submitted' : 'Enviada';
    } else if (state.allAnswered) {
      bgColor = scheme.primaryContainer.withValues(alpha: 0.3);
      fgColor = scheme.primary;
      icon = PhosphorIconsRegular.checkCircle;
      label = copy.isEnglish ? 'Ready' : 'Listo';
    } else {
      bgColor = scheme.surfaceContainerHighest.withValues(alpha: 0.5);
      fgColor = scheme.onSurfaceVariant;
      icon = PhosphorIconsRegular.clock;
      label = copy.t('Pendiente');
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fgColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: fgColor,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

/// Notice inline ligero (reemplaza NoticeBanner pesado).
class _InlineNotice extends StatelessWidget {
  const _InlineNotice({
    required this.message,
    required this.tone,
    required this.icon,
  });

  final String message;
  final AppTone tone;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    Color bg, fg, border;
    switch (tone) {
      case AppTone.danger:
        bg = isDark ? const Color(0xFF7F1D1D) : const Color(0xFFFEF2F2);
        fg = isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B);
        border = isDark ? const Color(0xFF991B1B) : const Color(0xFFE5B4B4);
        break;
      case AppTone.success:
        bg = isDark ? const Color(0xFF064E3B) : const Color(0xFFECFDF5);
        fg = isDark ? const Color(0xFF6EE7B7) : const Color(0xFF057A55);
        border = isDark ? const Color(0xFF057A55) : const Color(0xFFA7F3D0);
        break;
      default:
        bg = scheme.surfaceContainerHighest;
        fg = scheme.onSurfaceVariant;
        border = scheme.outlineVariant;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.m),
      padding: const EdgeInsets.all(AppSpacing.m),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadii.rMedium,
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: AppSpacing.s),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: fg,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

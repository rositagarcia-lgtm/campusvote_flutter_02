import 'package:flutter/material.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/theme/app_dimensions.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_motion.dart';
import '../../../../core/widgets/app_page_layout.dart';
import '../../../../core/widgets/app_status_chip.dart';
import '../../domain/rubric_levels.dart';
import '../../../settings/presentation/settings_copy.dart';
import '../providers/jury_state.dart';

/// Tarjeta de puntaje: anillo de avance que se llena al marcar criterios y,
/// cuando la hoja está finalizada, el puntaje sobre 20.
class RubricScoreCard extends StatelessWidget {
  const RubricScoreCard({super.key, required this.state});

  final RubricFormState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final evaluation = state.evaluation!;
    final score = evaluation.score;
    final total = evaluation.rubric.criteria.length;
    final checked = state.checkedCount;
    final usesLevels = evaluation.rubric.criteria.any(
      (criterion) => criterion.choice != null,
    );
    final markedPoints = state.answers.values.fold<double>(
      0,
      (sum, points) => sum + (points ?? 0),
    );
    // Máximo real de la rúbrica (el admin reparte 20 puntos entre criterios).
    final maxPoints = evaluation.rubric.criteria
        .where((criterion) => criterion.isActive)
        .fold<double>(0, (sum, criterion) => sum + criterion.points);
    final outOf = maxPoints > 0 ? maxPoints : 20.0;
    // El anillo avanza por puntos: un criterio que vale más pesa más.
    final ratio = (markedPoints / outOf).clamp(0.0, 1.0);

    return AppCard(
      child: Row(
        children: [
          SizedBox.square(
            dimension: 72,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: ratio),
              duration:
                  AppMotion.reduced(context) ? Duration.zero : AppMotion.medium,
              curve: AppMotion.emphasized,
              builder: (_, v, __) => Stack(
                fit: StackFit.expand,
                children: [
                  CircularProgressIndicator(
                    value: v,
                    strokeWidth: 7,
                    strokeCap: StrokeCap.round,
                    color: scheme.primary,
                    backgroundColor: scheme.primary.withValues(alpha: 0.12),
                  ),
                  Center(
                    child: Text(
                      usesLevels
                          ? formatRubricPoints(markedPoints)
                          : '$checked/$total',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  SettingsCopy.of(context).t(
                    evaluation.submitted ? 'Puntaje final' : 'Puntaje marcado',
                  ),
                  style: theme.textTheme.labelMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  // El score solo existe cuando la hoja está finalizada.
                  evaluation.submitted && score != null
                      ? '${_fmt(score)} / ${_fmt(outOf)}'
                      : '${_fmt(markedPoints)} / ${_fmt(outOf)}',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  usesLevels
                      ? SettingsCopy.of(context)
                          .gradedCriteria(state.gradedCount, total)
                      : SettingsCopy.of(context)
                          .checkedCriteria(checked, total),
                  style: theme.textTheme.bodySmall,
                ),
                if (evaluation.submittedAt != null) ...[
                  const SizedBox(height: AppSpacing.s),
                  const StatusChip(
                    label: 'Finalizado',
                    tone: AppTone.success,
                    icon: PhosphorIconsRegular.checkCircle,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class RubricProgressChip extends StatelessWidget {
  const RubricProgressChip({
    super.key,
    required this.completedProjects,
    required this.totalProjects,
  });

  final int completedProjects;
  final int totalProjects;

  @override
  Widget build(BuildContext context) {
    final copy = SettingsCopy.of(context);
    final complete = totalProjects > 0 && completedProjects >= totalProjects;
    final plan = RubricSubmissionPlan(
      completedProjects: completedProjects,
      totalProjects: totalProjects,
    );
    return StatusChip(
      label: plan.progressLabel(english: copy.isEnglish),
      tone: complete ? AppTone.success : AppTone.primary,
      icon: complete
          ? PhosphorIconsRegular.checkCircle
          : PhosphorIconsRegular.listChecks,
    );
  }
}

class RubricActionsBar extends StatelessWidget {
  const RubricActionsBar({
    super.key,
    required this.state,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final RubricFormState state;
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    return ActionFooter(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppButton(
            label: primaryLabel,
            onPressed: state.canFinalize ? onPrimary : null,
            isLoading: state.saving,
          ),
          if (secondaryLabel != null) ...[
            const SizedBox(height: AppSpacing.s),
            AppButton.outlined(
              label: secondaryLabel!,
              onPressed: state.canFinalize ? onSecondary : null,
              dense: true,
            ),
          ],
        ],
      ),
    );
  }
}

/// Pregunta si se cierra la rúbrica de este proyecto. No cambia los demás.
Future<bool> confirmRubricSaveDialog(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final copy = SettingsCopy.of(dialogContext);
      final theme = Theme.of(dialogContext);
      final scheme = theme.colorScheme;
      return Dialog(
        backgroundColor: scheme.surfaceContainerHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                copy.t('¿Estás seguro de que quieres finalizar este proyecto?'),
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                copy.t('Se cierra la rúbrica de este proyecto.'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(dialogContext).pop(false),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: scheme.onSurface,
                        side: BorderSide(color: scheme.outline),
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(copy.t('No')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(dialogContext).pop(true),
                      style: FilledButton.styleFrom(
                        backgroundColor: scheme.primary,
                        foregroundColor: scheme.onPrimary,
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(copy.t('Sí')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  return confirmed == true;
}

/// "12" o "12,5" o "6,67": sin decimales sobrantes.
String _fmt(double value) {
  final fixed = value.toStringAsFixed(value % 1 == 0 ? 0 : 2);
  return fixed.contains('.')
      ? fixed.replaceAll(RegExp(r'0+$'), '').replaceAll('.', ',')
      : fixed;
}

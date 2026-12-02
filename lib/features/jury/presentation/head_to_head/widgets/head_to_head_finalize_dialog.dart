import 'package:flutter/material.dart';

import '../../../../../core/theme/app_dimensions.dart';
import '../../../../settings/presentation/settings_copy.dart';
import '../../../data/models/jury_models.dart';
import '../../state/rubric_state.dart';

/// Modal profesional de confirmación al finalizar duelo 1 vs 1.
/// - Encabezado con ícono + título claro.
/// - Tarjeta resumen con puntajes finales sobre /20 (frente a frente).
/// - Nota discreta de bloqueo tras envío.
/// - Dos botones visibles, gap 12, altura 48dp.
Future<bool> confirmHeadToHeadFinalization(
  BuildContext context,
  List<RubricFormState> states,
  List<FairProjectModel> projects,
) async {
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (dialogContext) => _HeadToHeadFinalizeSheet(
      states: states,
      projects: projects,
    ),
  );
  return confirmed == true;
}

class _HeadToHeadFinalizeSheet extends StatelessWidget {
  const _HeadToHeadFinalizeSheet({
    required this.states,
    required this.projects,
  });

  final List<RubricFormState> states;
  final List<FairProjectModel> projects;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final copy = SettingsCopy.of(context);

    final score1 = _calcScore(states[0]);
    final score2 = _calcScore(states[1]);

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 24,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + AppSpacing.l,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: AppSpacing.s),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.onSurfaceVariant.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.l,
              AppSpacing.m,
              AppSpacing.l,
              AppSpacing.s,
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.sports_mma_outlined,
                    color: scheme.primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        copy.t('Confirmar envío de rúbricas'),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        copy.t(
                            'Se enviarán las rúbricas de ambos grupos. Esta acción no se puede deshacer.'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Scorecard
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l),
            child: _ScorecardCard(
              project1: projects[0],
              score1: score1,
              project2: projects[1],
              score2: score2,
            ),
          ),
          const SizedBox(height: AppSpacing.m),
          // Nota de bloqueo
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l),
            child: Row(
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    copy.t(
                        'Tras el envío, las evaluaciones quedarán bloqueadas y no se podrán modificar.'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.l),
          // Botones
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.onSurface,
                      side: BorderSide(color: scheme.outline),
                      shape: const StadiumBorder(),
                      minimumSize: const Size(double.infinity, 48),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(copy.t('Revisar')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    style: FilledButton.styleFrom(
                      backgroundColor: scheme.primary,
                      foregroundColor: scheme.onPrimary,
                      shape: const StadiumBorder(),
                      minimumSize: const Size(double.infinity, 48),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: Text(copy.t('Confirmar envío')),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  double _calcScore(RubricFormState state) {
    final evaluation = state.evaluation;
    if (evaluation == null) return 0;
    if (evaluation.submitted && evaluation.score != null) {
      return evaluation.score!;
    }
    final criteria =
        evaluation.rubric.criteria.where((criterion) => criterion.isActive);
    final maximum =
        criteria.fold<double>(0, (sum, criterion) => sum + criterion.points);
    if (maximum <= 0) return 0;
    final awarded = criteria.fold<double>(
      0,
      (sum, criterion) => sum + (state.answers[criterion.id] ?? 0),
    );
    return (awarded / maximum * 20).clamp(0, 20);
  }
}

class _ScorecardCard extends StatelessWidget {
  const _ScorecardCard({
    required this.project1,
    required this.score1,
    required this.project2,
    required this.score2,
  });

  final FairProjectModel project1;
  final double score1;
  final FairProjectModel project2;
  final double score2;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.m),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: AppRadii.rLarge,
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        children: [
          // Grupo 1
          _ScoreRow(
            label: 'Grupo 1',
            projectName: project1.name,
            score: score1,
            isLeading: score1 > score2,
          ),
          // Divisor
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
            child: Divider(
              color: scheme.outlineVariant,
              height: 1,
            ),
          ),
          // Grupo 2
          _ScoreRow(
            label: 'Grupo 2',
            projectName: project2.name,
            score: score2,
            isLeading: score2 > score1,
          ),
        ],
      ),
    );
  }
}

class _ScoreRow extends StatelessWidget {
  const _ScoreRow({
    required this.label,
    required this.projectName,
    required this.score,
    required this.isLeading,
  });

  final String label;
  final String projectName;
  final double score;
  final bool isLeading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Row(
      children: [
        // Badge grupo
        Container(
          width: 60,
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
          decoration: BoxDecoration(
            color: isLeading
                ? scheme.primaryContainer
                : scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: isLeading ? scheme.primary : scheme.onSurfaceVariant,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.m),
        // Info proyecto
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                projectName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (isLeading)
                Text(
                  'Lidera',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ),
        // Score
        RichText(
          text: TextSpan(
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              height: 1.1,
            ),
            children: [
              TextSpan(
                text: score
                    .toStringAsFixed(score == score.roundToDouble() ? 0 : 1),
                style: TextStyle(color: scheme.onSurface),
              ),
              TextSpan(
                text: ' / 20',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                  fontSize:
                      (theme.textTheme.headlineSmall?.fontSize ?? 22) * 0.65,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

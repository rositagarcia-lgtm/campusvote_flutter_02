import 'package:flutter/material.dart';

import '../../../../../core/theme/app_dimensions.dart';
import '../../../../../core/theme/app_icons.dart';
import '../../../../../core/widgets/app_status_chip.dart';
import '../../../../settings/presentation/settings_copy.dart';
import '../../../data/models/jury_models.dart';
import '../../../domain/rubric_levels.dart';
import '../../state/rubric_state.dart';

class HeadToHeadScoreboard extends StatelessWidget {
  const HeadToHeadScoreboard({
    super.key,
    required this.projects,
    required this.states,
  });

  final List<FairProjectModel> projects;
  final List<RubricFormState> states;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: _TeamScore(index: 0, project: projects[0], state: states[0]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s),
          child: Column(
            children: [
              Icon(Icons.sports_mma,
                  color: theme.colorScheme.primary, size: 28),
              Text(
                'VS',
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w900),
              ),
              Icon(Icons.sports_mma,
                  color: theme.colorScheme.primary, size: 28),
            ],
          ),
        ),
        Expanded(
          child: _TeamScore(index: 1, project: projects[1], state: states[1]),
        ),
      ],
    );
  }
}

class _TeamScore extends StatelessWidget {
  const _TeamScore({
    required this.index,
    required this.project,
    required this.state,
  });

  final int index;
  final FairProjectModel project;
  final RubricFormState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final copy = SettingsCopy.of(context);
    final ready = state.submitted || state.allAnswered;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Text(
            '${copy.isEnglish ? 'GROUP' : 'GRUPO'} ${index + 1}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            project.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            state.loading
                ? '— / 20'
                : '${formatRubricPoints(headToHeadScoreOutOfTwenty(state))} / 20',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          StatusChip(
            label: state.loading
                ? (copy.isEnglish ? 'Loading' : 'Cargando')
                : ready
                    ? (copy.isEnglish ? 'Ready ✓' : 'Listo ✓')
                    : copy.t('Pendiente'),
            tone: ready ? AppTone.success : AppTone.warning,
            icon: ready
                ? PhosphorIconsRegular.checkCircle
                : PhosphorIconsRegular.clock,
          ),
        ],
      ),
    );
  }
}

double headToHeadScoreOutOfTwenty(RubricFormState state) {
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

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_dimensions.dart';
import '../../../../../core/theme/app_icons.dart';
import '../../../../settings/presentation/settings_copy.dart';
import '../../../data/models/jury_models.dart';
import '../../../domain/rubric_levels.dart';
import '../../state/rubric_state.dart';

/// Scoreboard limpio para el duelo 1 vs 1.
/// - Badge circular "VS" central.
/// - Tarjetas de grupo con highlight del grupo activo.
/// - Marcador con jerarquía (puntos bold + "/ 20" secundario).
/// - Chip compacto de estado (Enviada/Listo/Pendiente) en el header.
class HeadToHeadScoreboard extends StatelessWidget {
  const HeadToHeadScoreboard({
    super.key,
    required this.projects,
    required this.states,
    this.activeGroup = 0,
    this.onGroupTap,
  });

  final List<FairProjectModel> projects;
  final List<RubricFormState> states;
  final int activeGroup;
  final void Function(int group)? onGroupTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _TeamScoreCard(
            index: 0,
            project: projects[0],
            state: states[0],
            isActive: activeGroup == 0,
            onTap: onGroupTap != null ? () => onGroupTap!(0) : null,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s,
            vertical: AppSpacing.xs,
          ),
          child: _VsBadge(),
        ),
        Expanded(
          child: _TeamScoreCard(
            index: 1,
            project: projects[1],
            state: states[1],
            isActive: activeGroup == 1,
            onTap: onGroupTap != null ? () => onGroupTap!(1) : null,
          ),
        ),
      ],
    );
  }
}

class _VsBadge extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: theme.colorScheme.outlineVariant,
          width: 1.5,
        ),
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      ),
      child: Text(
        'VS',
        style: theme.textTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w900,
          fontSize: 11,
          letterSpacing: 0.5,
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _TeamScoreCard extends StatelessWidget {
  const _TeamScoreCard({
    required this.index,
    required this.project,
    required this.state,
    required this.isActive,
    this.onTap,
  });

  final int index;
  final FairProjectModel project;
  final RubricFormState state;
  final bool isActive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final copy = SettingsCopy.of(context);

    final score = headToHeadScoreOutOfTwenty(state);
    final ready = state.submitted || state.allAnswered;

    final borderColor = isActive ? scheme.primary : scheme.outlineVariant;
    final backgroundColor = isActive
        ? scheme.primaryContainer.withValues(alpha: 0.18)
        : scheme.surfaceContainerLow;
    final shadowColor =
        isActive ? scheme.primary.withValues(alpha: 0.18) : Colors.transparent;

    return Semantics(
      button: onTap != null,
      label:
          '${copy.isEnglish ? 'Group' : 'Grupo'} ${index + 1}: ${project.name}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.all(AppSpacing.m),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor, width: isActive ? 2 : 1),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: shadowColor,
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Header: Grupo + chip de estado (apilados para evitar desbordamiento)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${copy.isEnglish ? 'Group' : 'Grupo'} ${index + 1}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: isActive ? scheme.primary : scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  _StatusChipCompact(ready: ready, submitted: state.submitted),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              // Nombre del proyecto
              Text(
                project.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              // Marcador con jerarquía
              RichText(
                text: TextSpan(
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                  children: [
                    TextSpan(
                      text: formatRubricPoints(score),
                      style: TextStyle(color: scheme.onSurface),
                    ),
                    TextSpan(
                      text: ' / 20',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w500,
                        fontSize:
                            (theme.textTheme.headlineSmall?.fontSize ?? 22) *
                                0.7,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChipCompact extends StatelessWidget {
  const _StatusChipCompact({required this.ready, required this.submitted});

  final bool ready;
  final bool submitted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final copy = SettingsCopy.of(context);

    late final Color bgColor;
    late final Color fgColor;
    late final IconData icon;
    late final String label;

    if (submitted) {
      bgColor = const Color(0xFF059669).withValues(alpha: 0.12); // emerald soft
      fgColor = const Color(0xFF059669); // emerald
      icon = Icons.lock_outline_rounded;
      label = copy.isEnglish ? 'Submitted' : 'Enviada';
    } else if (ready) {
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
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: fgColor),
          const SizedBox(width: 3),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: fgColor,
              fontWeight: FontWeight.w700,
              fontSize: 9.5,
            ),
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

import 'package:flutter/material.dart';

import '../../../../../core/theme/app_dimensions.dart';
import '../../../../../core/theme/app_icons.dart';
import '../../../../../core/widgets/app_status_chip.dart';
import '../../../../settings/presentation/settings_copy.dart';
import '../../../data/models/jury_models.dart';

class HeadToHeadMatchupCard extends StatelessWidget {
  const HeadToHeadMatchupCard({
    super.key,
    required this.projects,
    required this.submittedIds,
    required this.known,
    required this.canEvaluateDirectly,
    required this.onOpen,
  });

  final List<FairProjectModel> projects;
  final Set<String> submittedIds;
  final bool known;
  final bool canEvaluateDirectly;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final groupA = projects.isNotEmpty ? projects[0] : null;
    final groupB = projects.length > 1 ? projects[1] : null;
    final canOpen = groupA != null && groupB != null && canEvaluateDirectly;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.m),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: AppRadii.rLarge,
        border: Border.all(
          color: canOpen
              ? theme.colorScheme.primary.withValues(alpha: 0.45)
              : theme.colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _MatchupTeam(
                  label: 'GRUPO 1',
                  project: groupA,
                  submitted: known && groupA != null
                      ? submittedIds.contains(groupA.id)
                      : null,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s),
                child: Column(
                  children: [
                    Icon(
                      Icons.sports_mma,
                      size: 22,
                      color: theme.colorScheme.primary,
                    ),
                    Text(
                      'VS',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                      ),
                    ),
                    Icon(
                      Icons.sports_mma,
                      size: 22,
                      color: theme.colorScheme.primary,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _MatchupTeam(
                  label: 'GRUPO 2',
                  project: groupB,
                  submitted: known && groupB != null
                      ? submittedIds.contains(groupB.id)
                      : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: canOpen ? onOpen : null,
              icon: Icon(
                canOpen
                    ? PhosphorIconsRegular.notePencil
                    : PhosphorIconsRegular.lockSimple,
              ),
              label: Text(
                SettingsCopy.of(context).t(
                  canOpen
                      ? 'Evaluar duelo 1 vs 1'
                      : groupA == null || groupB == null
                          ? 'Duelo por definir'
                          : 'Firma la declaración para evaluar',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchupTeam extends StatelessWidget {
  const _MatchupTeam({
    required this.label,
    required this.project,
    required this.submitted,
  });

  final String label;
  final FairProjectModel? project;
  final bool? submitted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 100),
      padding: const EdgeInsets.all(AppSpacing.s),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: AppRadii.rMedium,
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            project?.name ?? 'Por definir',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          if (submitted != null) ...[
            const SizedBox(height: AppSpacing.xs),
            StatusChip(
              label: submitted! ? 'Rúbrica enviada' : 'Pendiente',
              tone: submitted! ? AppTone.success : AppTone.neutral,
              icon: submitted!
                  ? PhosphorIconsRegular.checkCircle
                  : PhosphorIconsRegular.clock,
            ),
          ],
        ],
      ),
    );
  }
}

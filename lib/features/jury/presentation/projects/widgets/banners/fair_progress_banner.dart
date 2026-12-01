// fair_progress_banner.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:campusvote_flutter/core/theme/app_icons.dart';
import 'package:campusvote_flutter/core/theme/app_dimensions.dart';
import 'package:campusvote_flutter/core/widgets/app_palette.dart';
import 'package:campusvote_flutter/features/settings/presentation/settings_copy.dart';
import 'package:campusvote_flutter/features/jury/presentation/state/jury_state.dart'
    show CategoryRubricProgress;
import 'package:campusvote_flutter/features/jury/data/models/jury_models.dart'
    show JuryProgressModel;
import 'package:campusvote_flutter/features/jury/presentation/providers/fairs/jury_fair_providers.dart'
    show categoryRubricProgressProvider;
import 'package:campusvote_flutter/features/jury/presentation/state/rubric_state.dart'
    show RubricSubmissionPlan;
import 'category_progress_chip.dart';
import 'progress_banner_skeleton.dart';

/// Avance de la evaluación en la feria por categoría.
///
/// Muestra el progreso de rúbricas finalizadas por categoría,
/// indicando cuáles están completas y cuáles tienen pendientes.
class FairProgressBanner extends ConsumerWidget {
  const FairProgressBanner({
    super.key,
    required this.fairId,
    required this.progress,
  });

  final String fairId;
  final JuryProgressModel progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progressAsync = ref.watch(categoryRubricProgressProvider(fairId));
    final theme = Theme.of(context);
    final copy = SettingsCopy.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProgressBannerContent(
          copy: copy,
          theme: theme,
          categoryProgress: progressAsync.valueOrNull ?? const {},
          progress: progress,
        ),
        if (progressAsync.isLoading) ...[
          const SizedBox(height: AppSpacing.s),
          const ProgressBannerSkeleton(),
        ],
        if (progressAsync.hasError) ...[
          const SizedBox(height: AppSpacing.s),
          const ProgressBannerError(),
        ],
      ],
    );
  }
}

class ProgressBannerError extends StatelessWidget {
  const ProgressBannerError({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final copy = SettingsCopy.of(context);
    return Text(
      copy.t('No se pudo cargar el progreso de evaluaciones'),
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.error,
      ),
    );
  }
}

class ProgressBannerContent extends StatelessWidget {
  const ProgressBannerContent({
    super.key,
    required this.copy,
    required this.theme,
    required this.categoryProgress,
    required this.progress,
  });

  final SettingsCopy copy;
  final ThemeData theme;
  final Map<String, CategoryRubricProgress> categoryProgress;
  final JuryProgressModel progress;

  @override
  Widget build(BuildContext context) {
    final muted = appMuted(theme.brightness == Brightness.dark);

    final totalProjects = progress.totalProjects;
    final totalCompleted = progress.completedProjects;
    final totalPending = progress.pendingProjects;
    final totalDrafts =
        categoryProgress.values.fold<int>(0, (sum, p) => sum + p.draftCount);
    final globalRatio = progress.ratio.clamp(0.0, 1.0);
    final allComplete = progress.isComplete;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                copy.t('Tu progreso de evaluación'),
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              RubricSubmissionPlan(
                completedProjects: totalCompleted,
                totalProjects: totalProjects,
              ).progressLabel(english: copy.isEnglish),
              style: theme.textTheme.labelLarge?.copyWith(
                color: muted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.s),
        ClipRRect(
          borderRadius: AppRadii.rSmall,
          child: LinearProgressIndicator(
            value: globalRatio,
            minHeight: 6,
            color: allComplete
                ? theme.colorScheme.tertiary
                : theme.colorScheme.primary,
            backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.12),
          ),
        ),
        const SizedBox(height: AppSpacing.m),
        // Leyenda por categoría
        Wrap(
          spacing: AppSpacing.s,
          runSpacing: AppSpacing.s,
          children: [
            for (final entry in categoryProgress.entries)
              CategoryProgressChip(
                categoryName: entry.value.categoryName ??
                    (entry.key == 'default' ? copy.t('General') : entry.key),
                progress: entry.value,
                theme: theme,
                copy: copy,
              ),
          ],
        ),
        if (totalPending > 0) ...[
          const SizedBox(height: AppSpacing.m),
          Row(
            children: [
              Icon(
                PhosphorIconsRegular.info,
                size: 16,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  totalDrafts > 0
                      ? copy.t(
                          'Debes finalizar $totalPending rúbrica(s) pendiente(s) ($totalDrafts en borrador sin enviar) para habilitar la votación oficial.',
                        )
                      : copy.t(
                          'Debes completar $totalPending rúbrica(s) pendiente(s) para habilitar la votación oficial.',
                        ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

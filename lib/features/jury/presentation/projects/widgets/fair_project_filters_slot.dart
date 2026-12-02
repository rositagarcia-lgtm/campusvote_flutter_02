import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_dimensions.dart';
import '../../../../../core/theme/app_icons.dart';
import '../../../../../core/widgets/app_notice.dart';
import '../../../../../core/widgets/app_status_chip.dart';
import '../../../../settings/presentation/settings_copy.dart';
import '../../../data/models/jury_models.dart';
import '../fair_project_filter.dart';
import 'fair_project_filter_bar.dart';

class FairProjectFiltersSlot extends StatelessWidget {
  const FairProjectFiltersSlot({
    super.key,
    required this.evaluations,
    required this.filter,
    required this.projects,
    required this.submittedIds,
    required this.onRetry,
    required this.onSelected,
  });

  final AsyncValue<List<JuryEvaluationSummaryModel>> evaluations;
  final FairProjectFilter filter;
  final List<FairProjectModel> projects;
  final Set<String> submittedIds;
  final VoidCallback onRetry;
  final ValueChanged<FairProjectFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    if (evaluations.isLoading) {
      return const LinearProgressIndicator(minHeight: 2);
    }
    if (evaluations.hasError) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const NoticeBanner(
            tone: AppTone.info,
            icon: PhosphorIconsRegular.info,
            message:
                'No pudimos cargar el estado de las rúbricas. Puedes abrir los proyectos y reintentar aquí.',
          ),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(PhosphorIconsRegular.arrowClockwise),
            label: Text(SettingsCopy.of(context).t('Reintentar estados')),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FairProjectFilterBar(
          selected: filter,
          projects: projects,
          submittedIds: submittedIds,
          onSelected: onSelected,
        ),
        const SizedBox(height: AppSpacing.m),
      ],
    );
  }
}

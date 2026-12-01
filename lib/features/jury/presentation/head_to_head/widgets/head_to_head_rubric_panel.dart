import 'package:flutter/material.dart';

import '../../../../../core/theme/app_dimensions.dart';
import '../../../../../core/widgets/app_error_view.dart';
import '../../../../../core/widgets/app_loader.dart';
import '../../../../../core/widgets/app_notice.dart';
import '../../../../../core/widgets/app_status_chip.dart';
import '../../../../settings/presentation/settings_copy.dart';
import '../../../data/models/jury_models.dart';
import '../../providers/forms/jury_rubric_provider.dart';
import '../../state/rubric_state.dart';
import '../../widgets/rubric_matrix_view.dart';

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
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.m),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${copy.isEnglish ? 'Group' : 'Grupo'} ${group + 1} · ${project.name}',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: AppSpacing.s),
            if (state.errorMessage != null)
              NoticeBanner(
                message: state.errorMessage!,
                tone: AppTone.danger,
                liveRegion: true,
              ),
            if (state.successMessage != null)
              NoticeBanner(
                message: state.successMessage!,
                tone: AppTone.success,
                liveRegion: true,
              ),
            if (state.loading)
              const AppLoader()
            else if (!state.hasData)
              AppErrorView(
                message: copy.t('No se pudo cargar la rúbrica'),
                onRetry: controller.load,
              )
            else ...[
              if (state.submitted)
                const NoticeBanner(
                  message: 'Esta rúbrica ya fue enviada y está bloqueada.',
                  tone: AppTone.success,
                ),
              RubricMatrixView(state: state, controller: controller),
            ],
          ],
        ),
      ),
    );
  }
}

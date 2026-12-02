import 'package:flutter/material.dart';

import '../../../../../core/theme/app_dimensions.dart';
import '../../../../../core/theme/app_icons.dart';
import '../../../../../core/widgets/app_button.dart';
import '../../../../settings/presentation/settings_copy.dart';

class HeadToHeadSubmissionActions extends StatelessWidget {
  const HeadToHeadSubmissionActions({
    super.key,
    required this.readyCount,
    required this.finalizing,
    required this.savingDrafts,
    required this.onFinalize,
    required this.onSaveDrafts,
  });

  final int readyCount;
  final bool finalizing;
  final bool savingDrafts;
  final VoidCallback onFinalize;
  final VoidCallback onSaveDrafts;

  @override
  Widget build(BuildContext context) {
    final copy = SettingsCopy.of(context);
    return SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.m,
              AppSpacing.s,
              AppSpacing.m,
              AppSpacing.xs,
            ),
            child: AppButton(
              label: copy.isEnglish
                  ? 'Finish duel and submit rubrics ($readyCount/2)'
                  : 'Finalizar duelo y enviar rúbricas ($readyCount/2)',
              icon: PhosphorIconsRegular.checkCircle,
              isLoading: finalizing,
              onPressed: readyCount == 2 && !finalizing && !savingDrafts
                  ? onFinalize
                  : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.m,
              0,
              AppSpacing.m,
              AppSpacing.s,
            ),
            child: AppButton.outlined(
              label: copy.t('Guardar borradores'),
              icon: Icons.save_outlined,
              dense: true,
              isLoading: savingDrafts,
              onPressed: finalizing || savingDrafts ? null : onSaveDrafts,
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/app_dimensions.dart';
import '../../../../../core/theme/app_icons.dart';
import '../../../../../core/widgets/app_button.dart';
import '../../../../../core/widgets/app_notice.dart';
import '../../../../../core/widgets/app_status_chip.dart';
import '../../../../settings/presentation/settings_copy.dart';
import '../../../data/models/jury_models.dart';

class HeadToHeadResultActions extends StatelessWidget {
  const HeadToHeadResultActions({
    super.key,
    required this.category,
    required this.statusLoading,
    required this.statusFailed,
    required this.fairId,
    required this.onRetry,
  });

  final VotingCategory? category;
  final bool statusLoading;
  final bool statusFailed;
  final String fairId;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final copy = SettingsCopy.of(context);
    final hasTieVote = !statusLoading &&
        !statusFailed &&
        category?.tieBreakerActive == true &&
        category?.hasVoted == false;
    final hasRecordedTie =
        category?.tieBreakerActive == true && category?.hasVoted == true;
    final message = statusLoading
        ? 'Rúbricas enviadas. Consultando el resultado del duelo.'
        : statusFailed || category == null
            ? 'Rúbricas enviadas. No se pudo confirmar el estado del desempate.'
            : hasTieVote
                ? 'Empate exacto por rúbrica. Puedes emitir el voto de desempate.'
                : hasRecordedTie
                    ? 'El voto de desempate ya fue registrado.'
                    : 'Duelo finalizado. El resultado se define por puntaje de rúbrica.';

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.m,
        AppSpacing.s,
        AppSpacing.m,
        AppSpacing.m,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NoticeBanner(
            message: copy.t(message),
            tone: hasTieVote ? AppTone.warning : AppTone.success,
          ),
          const SizedBox(height: AppSpacing.s),
          if (statusFailed)
            AppButton(
              label: copy.t('Actualizar estado'),
              icon: PhosphorIconsRegular.arrowClockwise,
              onPressed: onRetry,
            )
          else if (statusLoading || category == null)
            AppButton(
              label: copy.t('Verificando estado del desempate...'),
              icon: PhosphorIconsRegular.arrowClockwise,
              onPressed: null,
            )
          else if (hasTieVote)
            AppButton(
              label: copy.t('Votar desempate'),
              icon: PhosphorIconsRegular.arrowRight,
              onPressed: () => context.push('/jury/fair/$fairId/vote'),
            )
          else
            AppButton.outlined(
              label: copy.t('Volver a la feria'),
              icon: PhosphorIconsRegular.arrowLeft,
              onPressed: () => context.go('/jury/fair/$fairId'),
            ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/app_dimensions.dart';
import '../../../../../core/theme/app_icons.dart';
import '../../../../../core/widgets/app_button.dart';
import '../../../../settings/presentation/settings_copy.dart';
import '../../../data/models/jury_models.dart';

/// Acciones de resultado tras enviar ambas rúbricas del duelo.
/// - Estado de empate: ámbar suave + botón principal "Ir a votación de desempate".
/// - Sin empate: confirmación sobria + botón "Volver a la feria".
/// - Barra inferior limpia: un solo mensaje + botones 48dp altura.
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final hasTieVote = !statusLoading &&
        !statusFailed &&
        category?.tieBreakerActive == true &&
        category?.hasVoted == false;
    final hasRecordedTie =
        category?.tieBreakerActive == true && category?.hasVoted == true;

    // Mensaje y tono
    String message;
    Color surfaceColor;
    Color borderColor;
    Color textColor;
    IconData statusIcon;

    if (statusLoading || category == null) {
      message =
          copy.t('Rúbricas enviadas. Consultando el resultado del duelo.');
      surfaceColor = scheme.primaryContainer.withValues(alpha: 0.2);
      borderColor = scheme.primary.withValues(alpha: 0.3);
      textColor = scheme.primary;
      statusIcon = PhosphorIconsRegular.arrowClockwise;
    } else if (statusFailed) {
      message = copy.t(
        'Rúbricas enviadas. No se pudo confirmar el estado del desempate.',
      );
      surfaceColor = scheme.errorContainer.withValues(alpha: 0.2);
      borderColor = scheme.error.withValues(alpha: 0.3);
      textColor = scheme.error;
      statusIcon = PhosphorIconsRegular.warningCircle;
    } else if (hasTieVote) {
      message = copy.t('Empate en rúbrica — Requiere voto de desempate');
      surfaceColor =
          const Color(0xFFF59E0B).withValues(alpha: 0.12); // amber soft
      borderColor = const Color(0xFFF59E0B).withValues(alpha: 0.3);
      textColor = const Color(0xFFB45309); // amber 800
      statusIcon = PhosphorIconsRegular.flagCheckered;
    } else if (hasRecordedTie) {
      message = copy.t('El voto de desempate ya fue registrado.');
      surfaceColor = scheme.primaryContainer.withValues(alpha: 0.2);
      borderColor = scheme.primary.withValues(alpha: 0.3);
      textColor = scheme.primary;
      statusIcon = PhosphorIconsRegular.checkCircle;
    } else {
      message = copy.t('Duelo finalizado — Definido por rúbrica');
      surfaceColor =
          const Color(0xFF059669).withValues(alpha: 0.1); // emerald soft
      borderColor = const Color(0xFF059669).withValues(alpha: 0.25);
      textColor = const Color(0xFF057A55); // emerald 800
      statusIcon = PhosphorIconsRegular.medal;
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.m,
          AppSpacing.s,
          AppSpacing.m,
          AppSpacing.m,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Tarjeta de estado única
            Container(
              padding: const EdgeInsets.all(AppSpacing.m),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: AppRadii.rLarge,
                border: Border.all(color: borderColor),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(statusIcon, size: 22, color: textColor),
                  const SizedBox(width: AppSpacing.m),
                  Expanded(
                    child: Text(
                      message,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            // Botones
            if (statusFailed) ...[
              AppButton(
                label: copy.t('Actualizar estado'),
                icon: PhosphorIconsRegular.arrowClockwise,
                onPressed: onRetry,
              ),
            ] else if (statusLoading || category == null) ...[
              AppButton(
                label: copy.t('Verificando estado del desempate...'),
                icon: PhosphorIconsRegular.arrowClockwise,
                onPressed: null,
              ),
            ] else if (hasTieVote) ...[
              AppButton(
                label: copy.t('Ir a votación de desempate'),
                icon: PhosphorIconsRegular.arrowRight,
                onPressed: () => context.push('/jury/fair/$fairId/vote'),
              ),
            ] else ...[
              AppButton.outlined(
                label: copy.t('Volver a la feria'),
                icon: PhosphorIconsRegular.arrowLeft,
                onPressed: () => context.go('/jury/fair/$fairId'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// fair_actions_bar.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:campusvote_flutter/core/theme/app_icons.dart';
import 'package:campusvote_flutter/core/theme/app_dimensions.dart';
import 'package:campusvote_flutter/core/widgets/app_button.dart';
import 'package:campusvote_flutter/core/widgets/app_notice.dart';
import 'package:campusvote_flutter/core/widgets/app_status_chip.dart';
import 'package:campusvote_flutter/features/jury/data/models/jury_models.dart'
    show JuryProgressModel, VotingStatusModel;
import 'package:campusvote_flutter/features/settings/presentation/settings_copy.dart';
import 'package:campusvote_flutter/features/jury/presentation/state/jury_state.dart'
    show CategoryRubricProgress;
import 'package:campusvote_flutter/features/jury/presentation/providers/fairs/jury_fair_providers.dart'
    show categoryRubricProgressProvider;
import 'package:campusvote_flutter/features/jury/presentation/providers/progress/jury_progress_provider.dart'
    show juryProgressProvider;
import 'package:campusvote_flutter/features/jury/presentation/providers/jury_voting_status_provider.dart'
    show juryVotingStatusProvider;

enum FairCompletionAction { verifyStatus, tieVote, progress }

FairCompletionAction fairCompletionAction(VotingStatusModel? status) {
  if (status == null) return FairCompletionAction.verifyStatus;
  final hasPendingTie = status.categories
      .any((category) => category.tieBreakerActive && !category.hasVoted);
  return hasPendingTie
      ? FairCompletionAction.tieVote
      : FairCompletionAction.progress;
}

String fairCompletionLabel(FairCompletionAction action) => switch (action) {
      FairCompletionAction.verifyStatus => 'Actualizar estado',
      FairCompletionAction.tieVote => 'Ir a votaciÃ³n de desempate',
      FairCompletionAction.progress => 'Ver progreso y resumen',
    };

/// Accesos a progreso y votaciÃ³n oficial.
///
/// Viven aquÃ­, con etiqueta visible, en lugar de ser iconos sueltos en la barra
/// superior: en pantallas estrechas el texto es lo que explica la acciÃ³n.
class FairActionsBar extends ConsumerWidget {
  const FairActionsBar({super.key, required this.fairId, this.locked = false});

  final String fairId;

  /// Sin declaraciÃ³n firmada tampoco se vota.
  final bool locked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = SettingsCopy.of(context);
    final progressAsync = ref.watch(categoryRubricProgressProvider(fairId));
    final globalProgress = ref.watch(juryProgressProvider(fairId)).valueOrNull;
    final votingStatusAsync = ref.watch(juryVotingStatusProvider(fairId));
    final votingStatus = votingStatusAsync.valueOrNull;
    final hasActiveTie =
        votingStatus?.categories.any((c) => c.tieBreakerActive && !c.hasVoted);
    final hasCompletedTie =
        votingStatus?.categories.any((c) => c.tieBreakerActive && c.hasVoted) ??
            false;

    if (globalProgress?.isComplete == true) {
      return _CompletedRubricsActions(
        copy: copy,
        fairId: fairId,
        locked: locked,
        status: votingStatus,
        tieStatusFailed: votingStatusAsync.hasError,
        onRetryVotingStatus: () =>
            ref.invalidate(juryVotingStatusProvider(fairId)),
      );
    }

    return progressAsync.when(
      loading: () => _LoadingActionsBar(
        copy: copy,
        fairId: fairId,
        locked: locked,
      ),
      error: (_, __) => _ErrorActionsBar(
        copy: copy,
        fairId: fairId,
        locked: locked,
        onRetry: () => ref.invalidate(categoryRubricProgressProvider(fairId)),
      ),
      data: (categoryProgress) => _ActionsBarContent(
        copy: copy,
        fairId: fairId,
        locked: locked,
        categoryProgress: categoryProgress,
        globalProgress: globalProgress,
        votingStatus: votingStatus,
        hasActiveTie: hasActiveTie,
        hasCompletedTie: hasCompletedTie,
        tieStatusFailed: votingStatusAsync.hasError,
        onRetryVotingStatus: () =>
            ref.invalidate(juryVotingStatusProvider(fairId)),
      ),
    );
  }
}

class _LoadingActionsBar extends StatelessWidget {
  const _LoadingActionsBar({
    required this.copy,
    required this.fairId,
    required this.locked,
  });

  final SettingsCopy copy;
  final String fairId;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton.outlined(
          label: copy.t('Mi progreso'),
          icon: PhosphorIconsRegular.listChecks,
          dense: true,
          onPressed: () => context.push('/jury/fair/$fairId/progress'),
        ),
        const SizedBox(height: AppSpacing.s),
        AppButton(
          label: copy.t(
            locked ? 'VotaciÃ³n (firma primero)' : 'Verificando rÃºbricas...',
          ),
          icon: locked
              ? PhosphorIconsRegular.lockSimple
              : PhosphorIconsRegular.arrowClockwise,
          dense: true,
          onPressed: null,
        ),
      ],
    );
  }
}

class _ErrorActionsBar extends StatelessWidget {
  const _ErrorActionsBar({
    required this.copy,
    required this.fairId,
    required this.locked,
    required this.onRetry,
  });

  final SettingsCopy copy;
  final String fairId;
  final bool locked;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton.outlined(
          label: copy.t('Mi progreso'),
          icon: PhosphorIconsRegular.listChecks,
          dense: true,
          onPressed: () => context.push('/jury/fair/$fairId/progress'),
        ),
        const SizedBox(height: AppSpacing.s),
        if (locked) ...[
          AppButton(
            label: copy.t('VotaciÃ³n (firma primero)'),
            icon: PhosphorIconsRegular.lockSimple,
            dense: true,
            onPressed: null,
          ),
        ] else ...[
          AppButton.outlined(
            label: copy.t('No se pudo verificar rÃºbricas'),
            icon: PhosphorIconsRegular.warning,
            dense: true,
            onPressed: onRetry,
          ),
          const SizedBox(height: AppSpacing.s),
          AppButton(
            label: copy.t('VotaciÃ³n oficial'),
            icon: PhosphorIconsRegular.checkSquareOffset,
            dense: true,
            onPressed: null,
          ),
        ],
      ],
    );
  }
}

class _ActionsBarContent extends StatelessWidget {
  const _ActionsBarContent({
    required this.copy,
    required this.fairId,
    required this.locked,
    required this.categoryProgress,
    required this.globalProgress,
    required this.votingStatus,
    required this.hasActiveTie,
    required this.hasCompletedTie,
    required this.tieStatusFailed,
    required this.onRetryVotingStatus,
  });

  final SettingsCopy copy;
  final String fairId;
  final bool locked;
  final Map<String, CategoryRubricProgress> categoryProgress;
  final JuryProgressModel? globalProgress;
  final VotingStatusModel? votingStatus;
  final bool? hasActiveTie;
  final bool hasCompletedTie;
  final bool tieStatusFailed;
  final VoidCallback onRetryVotingStatus;

  @override
  Widget build(BuildContext context) {
    final progressBtn = AppButton.outlined(
      label: copy.t('Mi progreso'),
      icon: PhosphorIconsRegular.listChecks,
      dense: true,
      onPressed: () => context.push('/jury/fair/$fairId/progress'),
    );

    // Determinar si hay alguna categorÃ­a con rÃºbricas pendientes o sin proyectos
    final hasAnyPending = globalProgress == null
        ? categoryProgress.isEmpty ||
            categoryProgress.values.any((p) => !p.allSubmitted)
        : !globalProgress!.isComplete;
    final pendingCategories = categoryProgress.entries
        .where((e) => !e.value.allSubmitted)
        .map((e) => e.value)
        .toList();

    String voteLabel;
    IconData voteIcon;
    VoidCallback? voteOnPressed;

    if (locked) {
      voteLabel = copy.t('VotaciÃ³n (firma primero)');
      voteIcon = PhosphorIconsRegular.lockSimple;
      voteOnPressed = null;
    } else if (hasActiveTie == true &&
        (votingStatus?.categories.any((c) =>
                c.tieBreakerActive &&
                !c.hasVoted &&
                (categoryProgress[c.id]?.allSubmitted ?? false)) ??
            false)) {
      voteLabel = copy.t('Ir a votación de desempate');
      voteIcon = PhosphorIconsRegular.checkSquareOffset;
      voteOnPressed = () => context.push('/jury/fair/$fairId/vote');
    } else if (hasAnyPending) {
      final totalPending = globalProgress?.pendingProjects ??
          pendingCategories.fold<int>(0, (sum, p) => sum + p.pendingCount);
      voteLabel = totalPending > 0
          ? copy.t(hasActiveTie == true
              ? 'Completa $totalPending rÃºbrica(s) para votar el desempate'
              : 'Completa $totalPending rÃºbrica(s)')
          : copy.t('Completa las rÃºbricas de tu categorÃ­a');
      voteIcon = PhosphorIconsRegular.lockSimple;
      voteOnPressed = null;
    } else if (hasActiveTie == null && tieStatusFailed) {
      voteLabel = copy.t('No se pudo verificar el empate');
      voteIcon = PhosphorIconsRegular.warning;
      voteOnPressed = onRetryVotingStatus;
    } else if (hasActiveTie == null) {
      voteLabel = copy.t('Verificando estado del empate...');
      voteIcon = PhosphorIconsRegular.arrowClockwise;
      voteOnPressed = null;
    } else if (hasActiveTie == false) {
      voteLabel = copy.t(hasCompletedTie
          ? 'Voto de desempate emitido'
          : 'Sin empate activo; el resultado depende de la rÃºbrica');
      voteIcon = PhosphorIconsRegular.checkCircle;
      voteOnPressed = null;
    } else {
      voteLabel = copy.t('VotaciÃ³n de desempate');
      voteIcon = PhosphorIconsRegular.warning;
      voteOnPressed = () => context.push('/jury/fair/$fairId/vote');
    }

    final voteBtn = AppButton(
      label: voteLabel,
      icon: voteIcon,
      dense: true,
      onPressed: voteOnPressed,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 400) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              voteBtn,
              const SizedBox(height: AppSpacing.s),
              progressBtn,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: progressBtn),
            const SizedBox(width: AppSpacing.s),
            Expanded(child: voteBtn),
          ],
        );
      },
    );
  }
}

class _CompletedRubricsActions extends StatelessWidget {
  const _CompletedRubricsActions({
    required this.copy,
    required this.fairId,
    required this.locked,
    required this.status,
    required this.tieStatusFailed,
    required this.onRetryVotingStatus,
  });

  final SettingsCopy copy;
  final String fairId;
  final bool locked;
  final VotingStatusModel? status;
  final bool tieStatusFailed;
  final VoidCallback onRetryVotingStatus;

  @override
  Widget build(BuildContext context) {
    final action = fairCompletionAction(status);
    final hasRecordedTie = status?.categories.any(
            (category) => category.tieBreakerActive && category.hasVoted) ??
        false;
    final message = switch (action) {
      FairCompletionAction.verifyStatus => copy.t(
          tieStatusFailed
              ? 'No se pudo verificar el desempate. Actualiza el estado.'
              : 'Se estÃ¡ verificando el estado del desempate.',
        ),
      FairCompletionAction.tieVote => copy.t(
          'Todas las rÃºbricas fueron enviadas. Hay empate por rÃºbrica y falta elegir el desempate.',
        ),
      FairCompletionAction.progress => copy.t(
          hasRecordedTie
              ? 'Todas las rÃºbricas fueron enviadas. Tu voto de desempate quedÃ³ registrado.'
              : 'Todas las rÃºbricas fueron enviadas. El ganador se define por puntaje de rÃºbrica.',
        ),
    };
    final label = copy.t(fairCompletionLabel(action));
    final onPressed = locked
        ? null
        : switch (action) {
            FairCompletionAction.verifyStatus =>
              tieStatusFailed ? onRetryVotingStatus : null,
            FairCompletionAction.tieVote => () =>
                context.push('/jury/fair/$fairId/vote'),
            FairCompletionAction.progress => () =>
                context.push('/jury/fair/$fairId/progress'),
          };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NoticeBanner(
          tone: action == FairCompletionAction.tieVote
              ? AppTone.warning
              : action == FairCompletionAction.verifyStatus
                  ? AppTone.info
                  : AppTone.success,
          icon: action == FairCompletionAction.tieVote
              ? PhosphorIconsRegular.warning
              : PhosphorIconsRegular.checkCircle,
          message: message,
        ),
        const SizedBox(height: AppSpacing.s),
        AppButton(
          label: label,
          icon: action == FairCompletionAction.tieVote
              ? PhosphorIconsRegular.arrowRight
              : action == FairCompletionAction.verifyStatus
                  ? PhosphorIconsRegular.arrowClockwise
                  : PhosphorIconsRegular.listChecks,
          dense: true,
          onPressed: onPressed,
        ),
      ],
    );
  }
}

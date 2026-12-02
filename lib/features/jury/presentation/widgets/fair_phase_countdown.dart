import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_icons.dart';
import '../../../../core/widgets/app_countdown.dart';
import '../../data/models/jury_models.dart';
import '../providers/jury_providers.dart';
import '../providers/jury_voting_status_provider.dart';
import 'fair_phase_badge.dart';

/// Reloj de la feria según su fase, con fechas reales del servidor:
///
/// * vista previa → cuenta regresiva hasta que se puede calificar;
/// * en vivo → cuánto falta para el cierre y una barra del día de feria;
/// * terminó / inscripción abierta → una línea de estado, sin reloj.
class FairPhaseCountdown extends ConsumerStatefulWidget {
  const FairPhaseCountdown({super.key, required this.fair});

  final FairAssignmentModel fair;

  @override
  ConsumerState<FairPhaseCountdown> createState() => _FairPhaseCountdownState();
}

class _FairPhaseCountdownState extends ConsumerState<FairPhaseCountdown>
    with WidgetsBindingObserver {
  Timer? _openingTimer;
  bool _openingRefreshDone = false;

  FairAssignmentModel get fair => widget.fair;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _scheduleOpeningRefresh();
    });
  }

  @override
  void didUpdateWidget(covariant FairPhaseCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fair.phase != fair.phase ||
        oldWidget.fair.reviewOpensAt != fair.reviewOpensAt ||
        oldWidget.fair.startsAt != fair.startsAt) {
      _openingTimer?.cancel();
      _openingRefreshDone = false;
      _scheduleOpeningRefresh();
    }
  }

  @override
  void dispose() {
    _openingTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _openingTimer?.cancel();
      _openingTimer = null;
      return;
    }
    if (state != AppLifecycleState.resumed || fair.phase != JuryPhase.preview) {
      return;
    }
    final target = fair.reviewOpensAt ?? fair.startsAt;
    if (target != null && !DateTime.now().isBefore(target)) {
      _openingRefreshDone = false;
      _refreshOpeningState();
    } else {
      _scheduleOpeningRefresh();
    }
  }

  void _scheduleOpeningRefresh() {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    if (fair.phase != JuryPhase.preview || _openingRefreshDone) return;
    final target = fair.reviewOpensAt ?? fair.startsAt;
    if (target == null) return;
    final delay = target.difference(DateTime.now());
    _openingTimer = Timer(
      delay.isNegative ? Duration.zero : delay,
      _refreshOpeningState,
    );
  }

  void _refreshOpeningState() {
    if (!mounted || _openingRefreshDone) return;
    _openingRefreshDone = true;
    ref.invalidate(juryDashboardProvider);
    ref.invalidate(juryVotingStatusProvider(fair.fairId));
    ref.invalidate(juryProgressProvider(fair.fairId));
  }

  @override
  Widget build(BuildContext context) {
    final phase = fair.phase;
    final (_, icon, color) = FairPhaseBadge.describe(phase);
    final live = phase == JuryPhase.live;
    final target = switch (phase) {
      JuryPhase.preview => fair.reviewOpensAt ?? fair.startsAt,
      JuryPhase.live => fair.endsAt,
      _ => null,
    };
    return AppCountdown(
      key: ValueKey('${fair.fairId}-${phase.name}'),
      title: live ? 'Cierra en' : 'Podrás calificar en',
      spokenPrefix: live ? 'La feria cierra en' : 'Podrás calificar en',
      target: target,
      start: live ? fair.startsAt : null,
      color: color,
      icon: target == null
          ? icon
          : live
              ? PhosphorIconsRegular.timer
              : PhosphorIconsRegular.hourglass,
      doneMessage: switch (phase) {
        JuryPhase.ended =>
          'La feria terminó. Tus evaluaciones quedan registradas.',
        JuryPhase.beforePreview => fair.assignedCategoriesCount == 0
            ? 'Pendiente de asignación de categoría por el organizador.'
            : 'Verás los proyectos de tu categoría cuando cierre la inscripción.',
        JuryPhase.preview =>
          'Ya puedes estudiar los proyectos de tu categoría.',
        JuryPhase.live =>
          'La feria está en curso: ya puedes evaluar los proyectos asignados.',
      },
    );
  }
}

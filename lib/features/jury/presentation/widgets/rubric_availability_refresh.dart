import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/jury_providers.dart';
import '../providers/jury_voting_status_provider.dart';
import '../state/rubric_state.dart';

/// Reintenta las rúbricas bloqueadas al comenzar la feria y al volver a la app.
class RubricAvailabilityRefresh extends ConsumerStatefulWidget {
  const RubricAvailabilityRefresh({
    super.key,
    required this.rubrics,
    required this.opensAt,
    required this.child,
  });

  final List<RubricArgs> rubrics;
  final DateTime? opensAt;
  final Widget child;

  @override
  ConsumerState<RubricAvailabilityRefresh> createState() =>
      _RubricAvailabilityRefreshState();
}

class _RubricAvailabilityRefreshState
    extends ConsumerState<RubricAvailabilityRefresh>
    with WidgetsBindingObserver {
  Timer? _timer;
  Timer? _pollingTimer;
  bool _retriedAtOpening = false;
  bool _retriedAfterOpening = false;
  bool _delayedCheckScheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _scheduleOpeningRetry();
        _startPolling();
      }
    });
  }

  @override
  void didUpdateWidget(covariant RubricAvailabilityRefresh oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.opensAt != widget.opensAt ||
        oldWidget.rubrics.length != widget.rubrics.length ||
        !oldWidget.rubrics.toSet().containsAll(widget.rubrics)) {
      _timer?.cancel();
      _retriedAtOpening = false;
      _retriedAfterOpening = false;
      _delayedCheckScheduled = false;
      _scheduleOpeningRetry();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pollingTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _timer?.cancel();
      _pollingTimer?.cancel();
      _pollingTimer = null;
    } else if (state == AppLifecycleState.resumed) {
      _startPolling();
      _scheduleOpeningRetry();
      _refreshMetadata();
      _reloadWaitingRubrics();
    }
  }

  void _startPolling() {
    if (_pollingTimer != null) return;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    _pollingTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _refreshMetadata();
    });
  }

  void _refreshMetadata() {
    if (!mounted || widget.rubrics.isEmpty) return;
    final fairId = widget.rubrics.first.fairId;
    unawaited(ref.read(juryDashboardProvider.notifier).reload());
    unawaited(ref.read(fairProjectsProvider(fairId).notifier).reload());
    ref.invalidate(juryVotingStatusProvider(fairId));
  }

  void _scheduleOpeningRetry() {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    final opensAt = widget.opensAt;
    if (opensAt == null || _retriedAtOpening) return;
    final delay = opensAt.difference(DateTime.now());
    if (delay.isNegative) {
      _retryBlockedRubrics();
      return;
    }
    _timer = Timer(delay, _retryBlockedRubrics);
  }

  void _retryBlockedRubrics() {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (!mounted ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed)) {
      return;
    }
    final blocked = <RubricArgs>[];
    var loading = false;
    for (final args in widget.rubrics) {
      final state = ref.read(rubricFormProvider(args));
      if (juryRubricGate(state.errorMessage) == JuryRubricGate.waiting) {
        blocked.add(args);
      } else if (state.loading && !state.hasData) {
        loading = true;
      }
    }

    if (blocked.isEmpty) {
      if (loading && !_delayedCheckScheduled) {
        _delayedCheckScheduled = true;
        _timer = Timer(const Duration(seconds: 1), _retryBlockedRubrics);
      }
      return;
    }

    if (!_retriedAtOpening) {
      _retriedAtOpening = true;
    } else if (!_retriedAfterOpening) {
      _retriedAfterOpening = true;
    } else {
      return;
    }
    for (final args in blocked) {
      unawaited(ref.read(rubricFormProvider(args).notifier).load());
    }
  }

  void _reloadWaitingRubrics() {
    for (final args in widget.rubrics) {
      final state = ref.read(rubricFormProvider(args));
      if (!state.loading &&
          !state.hasData &&
          juryRubricGate(state.errorMessage) == JuryRubricGate.waiting) {
        unawaited(ref.read(rubricFormProvider(args).notifier).load());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    for (final args in widget.rubrics) {
      ref.listen(rubricFormProvider(args), (previous, next) {
        if (juryRubricGate(next.errorMessage) == JuryRubricGate.waiting &&
            widget.opensAt != null &&
            !widget.opensAt!.isAfter(DateTime.now()) &&
            !_retriedAfterOpening) {
          _timer?.cancel();
          _timer = Timer(
            _retriedAtOpening
                ? const Duration(seconds: 1)
                : const Duration(milliseconds: 500),
            _retryBlockedRubrics,
          );
        }
      });
    }
    return widget.child;
  }
}

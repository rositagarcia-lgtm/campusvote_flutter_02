import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/models/jury_models.dart';

List<DateTime> juryFairWindowDeadlines(
  Iterable<FairAssignmentModel> assignments,
) =>
    [
      for (final fair in assignments) ...[
        if (fair.registrationClosesAt != null) fair.registrationClosesAt!,
        if (fair.reviewOpensAt != null) fair.reviewOpensAt!,
        if (fair.startsAt != null) fair.startsAt!,
        if (fair.endsAt != null) fair.endsAt!,
      ],
    ];

/// Polls while the app is visible and refreshes immediately at a known window
/// boundary. Existing child state stays mounted throughout each refresh.
class JuryLiveRefresh extends StatefulWidget {
  const JuryLiveRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
    this.deadlines = const [],
    this.interval = const Duration(seconds: 15),
  });

  final Future<void> Function() onRefresh;
  final Widget child;
  final List<DateTime> deadlines;
  final Duration interval;

  @override
  State<JuryLiveRefresh> createState() => _JuryLiveRefreshState();
}

class _JuryLiveRefreshState extends State<JuryLiveRefresh>
    with WidgetsBindingObserver {
  Timer? _periodicTimer;
  Timer? _deadlineTimer;
  Future<void>? _refreshOperation;
  bool _isPaused = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _isPaused = WidgetsBinding.instance.lifecycleState ==
            AppLifecycleState.paused ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.inactive;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _startTimers();
    });
  }

  @override
  void didUpdateWidget(covariant JuryLiveRefresh oldWidget) {
    super.didUpdateWidget(oldWidget);
    _deadlineTimer?.cancel();
    _deadlineTimer = null;
    _scheduleDeadline();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _isPaused = true;
      _cancelTimers();
    } else if (state == AppLifecycleState.resumed) {
      _isPaused = false;
      _startTimers();
      unawaited(_refresh());
    }
  }

  @override
  void dispose() {
    _cancelTimers();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _startTimers() {
    if (!mounted || _isPaused) return;
    _periodicTimer ??= Timer.periodic(widget.interval, (_) {
      unawaited(_refresh());
    });
    _scheduleDeadline();
  }

  void _cancelTimers() {
    _periodicTimer?.cancel();
    _periodicTimer = null;
    _deadlineTimer?.cancel();
    _deadlineTimer = null;
  }

  void _scheduleDeadline() {
    if (!mounted || _isPaused) return;
    final now = DateTime.now();
    final futureDeadlines = widget.deadlines
        .where((deadline) => deadline.isAfter(now))
        .toList()
      ..sort();
    if (futureDeadlines.isEmpty) return;
    final delay = futureDeadlines.first.difference(now);
    _deadlineTimer = Timer(delay, () async {
      _deadlineTimer = null;
      await _refresh();
      _scheduleDeadline();
    });
  }

  Future<void> _refresh() async {
    if (!mounted || _isPaused) return;
    final active = _refreshOperation;
    if (active != null) return active;
    final operation = Future<void>.sync(widget.onRefresh);
    _refreshOperation = operation;
    try {
      await operation;
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'jury live refresh',
        ),
      );
    } finally {
      if (identical(_refreshOperation, operation)) _refreshOperation = null;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

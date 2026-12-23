import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

/// Tracks mobile interview security events (app switching and split-screen overlays).
class ProctorTracker extends ChangeNotifier with WidgetsBindingObserver {
  int integrityScore = 100;
  String? activeWarning;
  final List<String> warnings = [];

  DateTime _lastAlertAt = DateTime.fromMillisecondsSinceEpoch(0);
  double? _initialLogicalHeight;
  Timer? _clearTimer;
  bool _disposed = false;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isNotEmpty) {
      final view = views.first;
      _initialLogicalHeight = view.physicalSize.height / view.devicePixelRatio;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _recordWarning('App switch or screen leave detected! Stay on the interview screen.');
    }
  }

  @override
  void didChangeMetrics() {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isEmpty || _initialLogicalHeight == null) return;
    final view = views.first;
    final currentHeight = view.physicalSize.height / view.devicePixelRatio;
    final keyboardOpen = view.viewInsets.bottom > 50;
    if (!keyboardOpen && currentHeight < _initialLogicalHeight! * 0.72) {
      _recordWarning('Split-screen or floating overlay detected! Keep AInterview fullscreen.');
    }
  }

  void _recordWarning(String message) {
    if (_disposed) return;
    final now = DateTime.now();
    if (now.difference(_lastAlertAt).inSeconds < 5) return;
    _lastAlertAt = now;

    integrityScore = (integrityScore - 8).clamp(0, 100);
    activeWarning = message;
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    warnings.insert(0, '[$timeStr] $message');
    if (warnings.length > 20) warnings.removeLast();
    notifyListeners();

    _clearTimer?.cancel();
    _clearTimer = Timer(const Duration(seconds: 6), () {
      if (!_disposed) {
        activeWarning = null;
        notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _clearTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

/// Compact security strip + active warning banner for live mobile interviews.
class ProctorStatusBanner extends StatelessWidget {
  final ProctorTracker tracker;
  const ProctorStatusBanner({super.key, required this.tracker});

  @override
  Widget build(BuildContext context) {
    final isClean = tracker.integrityScore >= 85;
    final badgeColor = isClean ? AppColors.success : AppColors.error;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: AppColors.bgCard,
          child: Row(
            children: [
              Icon(
                isClean ? Icons.verified_user_outlined : Icons.gpp_maybe_rounded,
                size: 16,
                color: badgeColor,
              ),
              const SizedBox(width: 6),
              Text(
                'Proctored • Integrity ${tracker.integrityScore}%',
                style: AppTextStyles.bodySm.copyWith(
                  color: badgeColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                tracker.warnings.isEmpty
                    ? 'No alerts'
                    : '${tracker.warnings.length} alert${tracker.warnings.length > 1 ? 's' : ''}',
                style: AppTextStyles.bodySm.copyWith(
                  color: tracker.warnings.isEmpty ? AppColors.textSecondary : AppColors.error,
                ),
              ),
            ],
          ),
        ),
        if (tracker.activeWarning != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.error.withOpacity(0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.error),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    tracker.activeWarning!,
                    style: AppTextStyles.bodySm.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

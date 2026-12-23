import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';

/// Tracks mobile interview security events (app switching and split-screen overlays)
/// with a strict warning limit before terminating the session and logging out.
class ProctorTracker extends ChangeNotifier with WidgetsBindingObserver {
  static const int maxWarnings = 4;

  int integrityScore = 100;
  int warningCount = 0;
  bool limitExceeded = false;
  String? activeWarning;
  final List<String> warnings = [];

  DateTime _lastAlertAt = DateTime.fromMillisecondsSinceEpoch(0);
  double? _initialLogicalHeight;
  bool _disposed = false;
  VoidCallback? onLimitExceeded;

  void start({VoidCallback? onLimitExceeded}) {
    this.onLimitExceeded = onLimitExceeded;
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
      _recordWarning('App switch detected! Stay inside AInterview during the interview.');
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

  void dismissWarning() {
    if (limitExceeded || _disposed) return;
    activeWarning = null;
    notifyListeners();
  }

  void _recordWarning(String message) {
    if (_disposed || limitExceeded) return;
    final now = DateTime.now();
    if (now.difference(_lastAlertAt).inSeconds < 5) return;
    _lastAlertAt = now;

    warningCount += 1;
    limitExceeded = warningCount >= maxWarnings;
    integrityScore = (integrityScore - 25).clamp(0, 100);
    activeWarning = message;

    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    warnings.insert(0, '[$timeStr] (#$warningCount/$maxWarnings) $message');
    if (warnings.length > 20) warnings.removeLast();
    notifyListeners();

    if (limitExceeded) {
      onLimitExceeded?.call();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

/// Compact security strip + popup-style warning card for live mobile interviews.
class ProctorStatusBanner extends StatelessWidget {
  final ProctorTracker tracker;
  const ProctorStatusBanner({super.key, required this.tracker});

  @override
  Widget build(BuildContext context) {
    final isClean = tracker.warningCount == 0;
    final isDanger = tracker.warningCount >= ProctorTracker.maxWarnings - 1;
    final badgeColor = isClean
        ? AppColors.success
        : isDanger
            ? AppColors.error
            : Colors.amber.shade700;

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
                'Integrity ${tracker.integrityScore}%',
                style: AppTextStyles.bodySm.copyWith(
                  color: badgeColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Warnings ${tracker.warningCount}/${ProctorTracker.maxWarnings}',
                  style: AppTextStyles.bodySm.copyWith(
                    color: badgeColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (tracker.activeWarning != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF2B1218),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.error, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: AppColors.error, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        tracker.limitExceeded
                            ? 'Limit Reached (${tracker.warningCount}/${ProctorTracker.maxWarnings}) — Logging Out'
                            : tracker.warningCount == ProctorTracker.maxWarnings - 1
                                ? 'Final Warning (${tracker.warningCount}/${ProctorTracker.maxWarnings})'
                                : 'Security Warning (${tracker.warningCount}/${ProctorTracker.maxWarnings})',
                        style: AppTextStyles.label.copyWith(color: AppColors.error),
                      ),
                    ),
                    if (!tracker.limitExceeded)
                      GestureDetector(
                        onTap: tracker.dismissWarning,
                        child: const Icon(Icons.close, color: Colors.white70, size: 18),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  tracker.limitExceeded
                      ? 'Maximum warning limit reached. Ending session and logging you out.'
                      : tracker.activeWarning!,
                  style: AppTextStyles.bodySm.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

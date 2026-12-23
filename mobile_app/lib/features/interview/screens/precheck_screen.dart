// lib/features/interview/screens/precheck_screen.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_theme.dart';

class PreCheckScreen extends StatefulWidget {
  const PreCheckScreen({super.key});
  @override State<PreCheckScreen> createState() => _State();
}

class _State extends State<PreCheckScreen> {
  bool _mic = false, _camera = false, _ready = false;
  String _format = 'video';

  @override
  void initState() {
    super.initState();
    _loadFormatAndCheckPermissions();
  }

  Future<void> _loadFormatAndCheckPermissions() async {
    final prefs = await SharedPreferences.getInstance();
    final savedFormat = prefs.getString('selected_interview_format') ?? 'video';
    if (mounted) {
      setState(() {
        _format = savedFormat;
      });
    }
    await _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    final micStatus = await Permission.microphone.status;
    final camStatus = await Permission.camera.status;
    if (mounted) {
      setState(() {
        _mic = micStatus.isGranted;
        _camera = camStatus.isGranted;
      });
    }
  }

  Future<void> _requestMicPermission() async {
    final status = await Permission.microphone.request();
    if (mounted) {
      setState(() {
        _mic = status.isGranted;
      });
    }
  }

  Future<void> _requestCameraPermission() async {
    final status = await Permission.camera.request();
    if (mounted) {
      setState(() {
        _camera = status.isGranted;
      });
    }
  }

  bool _isReadyToStart() {
    if (_format == 'text') return true;
    if (_format == 'voice') return _mic;
    if (_format == 'video') return _mic; // Camera is optional, Microphone is required
    return false;
  }

  String _getStatusText() {
    if (_format == 'text') {
      return 'Connection verified. You are ready to start the text interview.';
    }
    if (_format == 'voice') {
      return _mic ? 'Microphone detected. You are ready to begin.' : 'Please allow microphone access to continue.';
    }
    // video
    if (_mic) {
      return _camera ? 'Camera and mic detected. Your interview will include a live video preview.' : 'Mic detected. Camera is optional — you can still do a voice interview.';
    }
    return 'Please allow microphone access to continue.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.bg,
    body: SafeArea(child: Column(children: [
      Container(
        color: AppColors.bgCard,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            IconButton(icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary, size: 20), onPressed: () => context.pop(), padding: EdgeInsets.zero, constraints: const BoxConstraints()),
            const SizedBox(width: 8),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('System Check', style: AppTextStyles.h3),
              Text("Step 5 of 5 • We'll check your camera, mic, and connection.", style: AppTextStyles.bodySm.copyWith(color: AppColors.textSecondary)),
            ])),
          ]),
          const SizedBox(height: 12),
          ClipRRect(borderRadius: BorderRadius.circular(4),
            child: const LinearProgressIndicator(value: 1.0, minHeight: 8, backgroundColor: Color(0xFFE2E8F0), color: AppColors.primary)),
        ]),
      ),
      Expanded(child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          // Camera Check Card (only shown for Video Call format)
          if (_format == 'video') ...[
            _CheckCard(
              icon: _camera ? Icons.videocam_rounded : Icons.videocam_off_rounded,
              title: 'Camera',
              subtitle: _camera ? '✅ Live — looking good!' : 'Not available or blocked (optional)',
              checked: _camera,
              isOptional: true,
              onTap: _requestCameraPermission,
            ),
            const SizedBox(height: 12),
          ],
          // Microphone Check Card (shown for Video and Voice formats)
          if (_format == 'video' || _format == 'voice') ...[
            _CheckCard(
              icon: Icons.mic_rounded,
              title: 'Microphone',
              subtitle: _mic ? 'Microphone detected' : 'Allow microphone access to continue',
              checked: _mic,
              isOptional: false,
              onTap: _requestMicPermission,
            ),
            const SizedBox(height: 12),
          ],
          // Connection Check Card (always shown)
          _CheckCard(
            icon: Icons.wifi_rounded,
            title: 'Connection',
            subtitle: 'Excellent connection',
            checked: true,
            isOptional: false,
            onTap: () {},
          ),
          const SizedBox(height: 20),
          // Status banner
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _isReadyToStart() ? AppColors.emeraldBg : AppColors.amberBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _isReadyToStart() ? const Color(0xFFD1FAE5) : const Color(0xFFFEF3C7)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                _isReadyToStart() ? '✅ Ready to start!' : '⚠️ Permissions needed',
                style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600, color: _isReadyToStart() ? const Color(0xFF065F46) : const Color(0xFF92400E)),
              ),
              const SizedBox(height: 4),
              Text(
                _getStatusText(),
                style: AppTextStyles.bodySm.copyWith(color: _isReadyToStart() ? const Color(0xFF059669) : const Color(0xFFB45309)),
              ),
            ]),
          ),
          const SizedBox(height: 20),
          // Ready switch
          Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
            child: SwitchListTile(
              value: _ready, 
              onChanged: _isReadyToStart() ? (v) => setState(() => _ready = v) : null,
              title: Text("I'm ready to begin", style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w500)),
              activeColor: AppColors.primary,
            ),
          ),
        ]),
      )),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(color: AppColors.bgCard, border: Border(top: BorderSide(color: AppColors.border))),
        child: SizedBox(width: double.infinity,
          child: ElevatedButton(
            onPressed: (_ready && _isReadyToStart()) ? () {
              if (_format == 'text') {
                context.go('/live-text');
              } else {
                context.go('/live-voice');
              }
            } : null,
            child: const Text('Start Interview'),
          )),
      ),
    ])),
  );
}

class _CheckCard extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final bool checked, isOptional;
  final VoidCallback onTap;
  const _CheckCard({required this.icon, required this.title, required this.subtitle, required this.checked, required this.isOptional, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: const [BoxShadow(color: Color(0x06000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Row(children: [
        Container(
          width: 40, height: 40,
          decoration: BoxDecoration(
            color: checked ? AppColors.emeraldBg : (isOptional ? AppColors.amberBg : AppColors.roseBg),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: checked ? AppColors.success : (isOptional ? AppColors.warning : AppColors.error), size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600)),
          Text(subtitle, style: AppTextStyles.bodySm.copyWith(color: AppColors.textSecondary)),
        ])),
        Icon(
          checked ? Icons.check_circle_rounded : Icons.error_outline_rounded,
          color: checked ? AppColors.success : (isOptional ? AppColors.warning : AppColors.error),
          size: 22,
        ),
      ]),
    ),
  );
}

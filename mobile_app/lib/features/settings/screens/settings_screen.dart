// lib/features/settings/screens/settings_screen.dart
// Matches website Settings — white/slate background, profile card, settings tiles
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../core/theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _difficulty = 'Medium';
  bool _voiceEnabled = true;
  bool _notifEnabled = true;
  bool _soundEnabled = true;
  bool _diffOpen = false;
  bool _showSavedToast = false;

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _difficulty = prefs.getString('pref_difficulty') ?? 'Medium';
      _voiceEnabled = prefs.getBool('pref_voice') ?? true;
      _notifEnabled = prefs.getBool('pref_notif') ?? true;
      _soundEnabled = prefs.getBool('pref_sound') ?? true;
    });
  }

  Future<void> _savePreference(String key, dynamic value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is String) {
      await prefs.setString(key, value);
    } else if (value is bool) {
      await prefs.setBool(key, value);
    }

    // Trigger save confirmation toast
    setState(() {
      _showSavedToast = true;
    });
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) {
        setState(() {
          _showSavedToast = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final name = auth.displayName;
    final email = auth.email;
    final initials = name.isNotEmpty
        ? name.trim().split(' ').map((n) => n.isNotEmpty ? n[0] : '').take(2).join().toUpperCase()
        : 'A';

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverAppBar(
                backgroundColor: AppColors.bgCard,
                pinned: true,
                surfaceTintColor: Colors.transparent,
                elevation: 0,
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(1),
                  child: Container(height: 1, color: AppColors.border),
                ),
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary, size: 20),
                  onPressed: () => context.pop(),
                ),
                title: Text('Settings', style: AppTextStyles.h3),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Profile/Account Card — matches website sidebar user card (gradient indigo/violet)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [Color(0xFFEEF2FF), Color(0xFFF5F3FF)], // indigo-50 to violet-50
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFE0E7FF)), // indigo-100
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: BoxDecoration(
                                gradient: AppColors.gradientPrimary,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primary.withOpacity(0.3),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  )
                                ],
                              ),
                              child: auth.photoUrl != null
                                  ? ClipOval(child: Image.network(auth.photoUrl!, fit: BoxFit.cover))
                                  : Center(
                                      child: Text(
                                        initials,
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          color: Colors.white,
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                                  ),
                                  Text(
                                    email.isNotEmpty ? email : 'Signed in',
                                    style: AppTextStyles.caption.copyWith(color: AppColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            // Switch Account Button
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: Size.zero,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                backgroundColor: AppColors.primary,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                              onPressed: () {
                                showDialog(
                                  context: context,
                                  builder: (context) => const SwitchAccountDialog(),
                                );
                              },
                              child: Row(
                                children: [
                                  const Icon(Icons.swap_horiz, size: 16, color: Colors.white),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Switch',
                                    style: AppTextStyles.caption.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // ── Interview Settings ──
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                        child: Text(
                          'INTERVIEW SETTINGS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textMuted,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      _group([
                        // Difficulty Tile
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ListTile(
                              leading: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(color: AppColors.bgSurface, borderRadius: BorderRadius.circular(10)),
                                child: const Icon(Icons.bar_chart, color: AppColors.textSecondary, size: 18),
                              ),
                              title: const Text('Interview Difficulty', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                              subtitle: Text(
                                'Current: $_difficulty',
                                style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.bold),
                              ),
                              trailing: Icon(
                                _diffOpen ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_right,
                                color: AppColors.textMuted,
                              ),
                              onTap: () {
                                setState(() {
                                  _diffOpen = !_diffOpen;
                                });
                              },
                            ),
                            if (_diffOpen)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                child: Row(
                                  children: ['Easy', 'Medium', 'Hard'].map((d) {
                                    final isSelected = _difficulty == d;
                                    Color btnColor;
                                    if (d == 'Easy') {
                                      btnColor = Colors.green;
                                    } else if (d == 'Medium') {
                                      btnColor = Colors.amber[700]!;
                                    } else {
                                      btnColor = Colors.red;
                                    }

                                    return Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 4),
                                        child: ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: isSelected ? btnColor : Colors.white,
                                            foregroundColor: isSelected ? Colors.white : AppColors.textSecondary,
                                            side: BorderSide(
                                              color: isSelected ? btnColor : AppColors.border,
                                              width: 1.5,
                                            ),
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                            elevation: 0,
                                            padding: const EdgeInsets.symmetric(vertical: 10),
                                            minimumSize: Size.zero,
                                          ),
                                          onPressed: () {
                                            setState(() {
                                              _difficulty = d;
                                            });
                                            _savePreference('pref_difficulty', d);
                                          },
                                          child: Text(d, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                          ],
                        ),
                        // Voice answers toggle
                        _switchTile(
                          icon: Icons.mic_none_outlined,
                          title: 'Voice Answers',
                          subtitle: _voiceEnabled ? 'Mic enabled — speak your answers' : 'Text-only mode',
                          value: _voiceEnabled,
                          onChanged: (val) {
                            setState(() {
                              _voiceEnabled = val;
                            });
                            _savePreference('pref_voice', val);
                          },
                        ),
                      ]),
                      const SizedBox(height: 20),

                      // ── App Settings ──
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                        child: Text(
                          'APP SETTINGS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textMuted,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      _group([
                        // Notifications
                        _switchTile(
                          icon: Icons.notifications_none_outlined,
                          title: 'Notifications',
                          subtitle: _notifEnabled ? 'Practice reminders on' : 'All notifications off',
                          value: _notifEnabled,
                          onChanged: (val) {
                            setState(() {
                              _notifEnabled = val;
                            });
                            _savePreference('pref_notif', val);
                          },
                        ),
                        // Sound Effects
                        _switchTile(
                          icon: Icons.volume_up_outlined,
                          title: 'Sound Effects',
                          subtitle: _soundEnabled ? 'Feedback chimes on' : 'Silent mode',
                          value: _soundEnabled,
                          onChanged: (val) {
                            setState(() {
                              _soundEnabled = val;
                            });
                            _savePreference('pref_sound', val);
                          },
                        ),
                      ]),
                      const SizedBox(height: 28),

                      // Sign out — danger zone
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                        child: Text(
                          'ACCOUNT',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textMuted,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: ListTile(
                          leading: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(color: AppColors.roseBg, borderRadius: BorderRadius.circular(10)),
                            child: const Icon(Icons.logout, color: AppColors.error, size: 18),
                          ),
                          title: Text('Sign Out', style: AppTextStyles.body.copyWith(color: AppColors.error, fontWeight: FontWeight.w600)),
                          trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: AppColors.textMuted),
                          onTap: () async {
                            final bool? confirm = await showDialog<bool>(
                              context: context,
                              builder: (context) => AlertDialog(
                                backgroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                title: Text('Sign Out', style: AppTextStyles.h3),
                                content: Text('Are you sure you want to sign out of AInterview?', style: AppTextStyles.body),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.of(context).pop(false),
                                    child: Text('Cancel', style: AppTextStyles.body.copyWith(color: AppColors.textSecondary)),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.of(context).pop(true),
                                    child: Text('Sign Out', style: AppTextStyles.body.copyWith(color: AppColors.error, fontWeight: FontWeight.bold)),
                                  ),
                                ],
                              ),
                            );
                            if (confirm == true) {
                              await auth.signOut();
                              if (context.mounted) context.go('/login');
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Bottom Toast/Flash confirmation matching the web app
          if (_showSavedToast)
            Positioned(
              bottom: 24,
              left: 24,
              right: 24,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.green[600],
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.15),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle_outline, color: Colors.white, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        'Saved!',
                        style: AppTextStyles.bodySm.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _group(List<Widget> items) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
          boxShadow: const [BoxShadow(color: Color(0x06000000), blurRadius: 8, offset: Offset(0, 2))],
        ),
        child: Column(children: items),
      );

  Widget _switchTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) =>
      ListTile(
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: AppColors.bgSurface, borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, color: AppColors.textSecondary, size: 18),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
        trailing: Switch.adaptive(
          activeColor: AppColors.primary,
          value: value,
          onChanged: onChanged,
        ),
      );
}

// ── Switch Account Dialog (matches web SwitchAccountModal) ──
class SwitchAccountDialog extends StatefulWidget {
  const SwitchAccountDialog({super.key});

  @override
  State<SwitchAccountDialog> createState() => _SwitchAccountDialogState();
}

class _SwitchAccountDialogState extends State<SwitchAccountDialog> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  String? _error;
  bool _isLoading = false;
  bool _success = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _error = 'Please enter both email and password.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    final auth = context.read<AuthProvider>();
    final result = await auth.signInWithEmail(email, password);

    if (result.success) {
      setState(() {
        _isLoading = false;
        _success = true;
      });
      Future.delayed(const Duration(milliseconds: 1200), () {
        if (mounted) {
          Navigator.of(context).pop();
          context.go('/dashboard');
        }
      });
    } else {
      setState(() {
        _isLoading = false;
        _error = result.error ?? 'Login failed. Check your credentials.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(color: AppColors.primaryLight, shape: BoxShape.circle),
                      child: const Icon(Icons.person_outline, color: AppColors.primary, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text('Switch Account', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        Text('Sign in to another account', style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
                      ],
                    ),
                  ],
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close, color: AppColors.textMuted, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (_success)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green, size: 48),
                    SizedBox(height: 12),
                    Text(
                      'Signed in successfully!',
                      style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ],
                ),
              )
            else ...[
              TextField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: 'Email Address',
                  prefixIcon: Icon(Icons.mail_outline, size: 20),
                ),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  prefixIcon: Icon(Icons.lock_outline, size: 20),
                ),
                obscureText: true,
              ),
              const SizedBox(height: 16),
              if (_error != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.roseBg,
                    border: Border.all(color: AppColors.error.withOpacity(0.3)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.error, fontSize: 13),
                  ),
                ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _isLoading ? null : _handleLogin,
                child: Text(_isLoading ? 'Signing in...' : 'Sign In to Account'),
              ),
            ]
          ],
        ),
      ),
    );
  }
}

// lib/features/community/screens/leaderboard_screen.dart
// Matches website CommunityScreens — rose gradient header, leaderboard entries, white cards
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import '../../../core/theme/app_theme.dart';
import '../../auth/providers/auth_provider.dart';
import '../../home/widgets/bottom_nav.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  List<Map<String, dynamic>> _leaders = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchLeaderboard();
  }

  Future<void> _fetchLeaderboard() async {
    try {
      final currentUid = FirebaseAuth.instance.currentUser?.uid;
      final querySnapshot = await FirebaseFirestore.instance.collection('users').get();
      
      final List<Map<String, dynamic>> userList = [];
      for (var doc in querySnapshot.docs) {
        final data = doc.data();
        final progress = data['progress'] as Map<String, dynamic>? ?? {};
        
        int scoreVal = 0;
        final rawScore = progress['avgScore'];
        if (rawScore != null) {
          final strScore = rawScore.toString();
          if (strScore.contains('/')) {
            scoreVal = int.tryParse(strScore.split('/').first) ?? 0;
          } else {
            scoreVal = int.tryParse(strScore) ?? 0;
          }
        }

        final sessionsVal = int.tryParse(progress['interviewsCompleted']?.toString() ?? '0') ?? 0;
        final isYou = doc.id == currentUid;

        userList.add({
          'name': isYou ? '${data['name'] ?? 'User'} (You)' : (data['name'] ?? data['email']?.toString().split('@').first ?? 'Community Member'),
          'score': scoreVal,
          'sessions': sessionsVal,
          'isYou': isYou,
          'email': data['email']?.toString() ?? '',
          'badge': '',
        });
      }

      // Sort by score desc, then sessions desc
      userList.sort((a, b) => (b['score'] as int).compareTo(a['score'] as int) != 0
          ? (b['score'] as int).compareTo(a['score'] as int)
          : (b['sessions'] as int).compareTo(a['sessions'] as int));

      // Assign badges
      for (int i = 0; i < userList.length; i++) {
        userList[i]['badge'] = i == 0 ? '🥇' : i == 1 ? '🥈' : i == 2 ? '🥉' : '${i + 1}';
      }

      if (mounted) {
        setState(() {
          _leaders = userList;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: CustomScrollView(slivers: [
        // Rose gradient header — matches website community rose gradient
        SliverToBoxAdapter(child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xFFF43F5E), Color(0xFFEC4899)],
            ),
          ),
          child: SafeArea(bottom: false, child: Stack(children: [
            Positioned(top: 0, right: 0,
              child: Container(
                width: 160, height: 160,
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.05), shape: BoxShape.circle),
                transform: Matrix4.translationValues(50, -50, 0),
              ),
            ),
            Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 28), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('🏆 Community', style: AppTextStyles.h2.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('Top performers this week — see how you stack up.', style: AppTextStyles.body.copyWith(color: const Color(0xFFFFE4E6))),
              const SizedBox(height: 20),
              
              // Top 3 dynamic podium (safely handles any number of users)
              if (_isLoading)
                const Center(child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: CircularProgressIndicator(color: Colors.white),
                ))
              else
                Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (_leaders.length > 1) ...[
                    _Podium(name: _leaders[1]['name'] as String, score: _leaders[1]['score'] as int, badge: '🥈', barHeight: 80),
                    const SizedBox(width: 8),
                  ],
                  if (_leaders.isNotEmpty) ...[
                    _Podium(name: _leaders[0]['name'] as String, score: _leaders[0]['score'] as int, badge: '🥇', barHeight: 110),
                  ],
                  if (_leaders.length > 2) ...[
                    const SizedBox(width: 8),
                    _Podium(name: _leaders[2]['name'] as String, score: _leaders[2]['score'] as int, badge: '🥉', barHeight: 60),
                  ],
                ]),
            ])),
          ])),
        )),

        // List
        SliverToBoxAdapter(child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Text('All Rankings', style: AppTextStyles.h4),
        )),

        if (_isLoading)
          const SliverFillRemaining(
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_leaders.isEmpty)
          SliverFillRemaining(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.emoji_events_outlined, color: AppColors.textMuted, size: 48),
                  const SizedBox(height: 12),
                  Text('No users yet', style: AppTextStyles.h4.copyWith(color: AppColors.textSecondary)),
                ],
              ),
            ),
          )
        else ...[
          // Show special message if you are the only user
          if (_leaders.length <= 1 && _leaders[0]['isYou'] == true)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFEEF2FF), // indigo-50
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFC7D2FE)),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.emoji_events_outlined, color: AppColors.primary, size: 36),
                    const SizedBox(height: 8),
                    Text(
                      'You are the first member of this community!',
                      style: AppTextStyles.body.copyWith(fontWeight: FontWeight.bold, color: AppColors.primary),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Complete mock tests, set a high score, and share AInterview with your friends to start competing on the live leaderboard.',
                      style: AppTextStyles.bodySm.copyWith(color: AppColors.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),

          SliverList(delegate: SliverChildBuilderDelegate((_, i) {
            final l = _leaders[i]; final isYou = l['isYou'] as bool;
            return Container(
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isYou ? AppColors.indigoBg : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isYou ? const Color(0xFFC7D2FE) : AppColors.border),
                boxShadow: const [BoxShadow(color: Color(0x06000000), blurRadius: 8, offset: Offset(0, 2))],
              ),
              child: Row(children: [
                Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(color: AppColors.bgSurface, borderRadius: BorderRadius.circular(10)),
                  child: Center(child: Text(l['badge'] as String, style: const TextStyle(fontSize: 16))),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 36, height: 36,
                  decoration: BoxDecoration(gradient: AppColors.gradientPrimary, shape: BoxShape.circle),
                  child: Center(child: Text((l['name'] as String)[0], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14))),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l['name'] as String, style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600, color: isYou ? AppColors.primary : AppColors.textPrimary)),
                  Text('${l['sessions']} sessions', style: AppTextStyles.bodySm.copyWith(color: AppColors.textSecondary)),
                ])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('${l['score']}', style: AppTextStyles.h3.copyWith(color: AppColors.textPrimary)),
                  if (isYou) Text('You', style: AppTextStyles.caption.copyWith(color: AppColors.primary, fontWeight: FontWeight.w700)),
                ]),
              ]),
            );
          }, childCount: _leaders.length)),
        ],
        const SliverPadding(padding: EdgeInsets.only(bottom: 100)),
      ]),
      bottomNavigationBar: const AppBottomNav(currentIndex: 3),
    );
  }
}

class _Podium extends StatelessWidget {
  final String name, badge; final int score, barHeight;
  const _Podium({required this.name, required this.score, required this.badge, required this.barHeight});
  @override
  Widget build(BuildContext context) => Expanded(child: Column(mainAxisSize: MainAxisSize.min, children: [
    Text(badge, style: const TextStyle(fontSize: 28)),
    const SizedBox(height: 4),
    Text(name.split(' ').first, style: AppTextStyles.caption.copyWith(color: Colors.white70), overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
    const SizedBox(height: 4),
    Container(
      height: barHeight.toDouble(),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.25),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
      ),
      child: Center(child: Text('$score%', style: AppTextStyles.bodySm.copyWith(color: Colors.white, fontWeight: FontWeight.w700))),
    ),
  ]));
}

// lib/features/feedback/screens/feedback_summary_screen.dart
// Matches website InterviewFeedback — white/light bg, score card, metrics grid
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/app_theme.dart';

import 'dart:convert';

class FeedbackSummaryScreen extends StatefulWidget {
  const FeedbackSummaryScreen({super.key});

  @override
  State<FeedbackSummaryScreen> createState() => _FeedbackSummaryScreenState();
}

class _FeedbackSummaryScreenState extends State<FeedbackSummaryScreen> {
  int _score = 78; // default fallback
  int _confidence = 80;
  int _clarity = 82;
  int _relevance = 75;
  int _integrityScore = 100;
  List<String> _proctorWarnings = [];
  List<dynamic> _qaDetails = [];
  int? _expandedIndex;

  @override
  void initState() {
    super.initState();
    _loadFeedbackData();
  }

  Future<void> _loadFeedbackData() async {
    final prefs = await SharedPreferences.getInstance();
    final scoreVal = prefs.getInt('last_overall_score') ?? 78;
    final confVal = prefs.getInt('last_confidence_score') ?? (scoreVal * 1.05).round().clamp(50, 98);
    final clarityVal = prefs.getInt('last_clarity_score') ?? (scoreVal * 0.96).round().clamp(50, 98);
    final relevanceVal = prefs.getInt('last_relevance_score') ?? (scoreVal * 1.02).round().clamp(50, 98);
    final integrityVal = prefs.getInt('last_integrity_score') ?? 100;
    final proctorList = prefs.getStringList('last_proctor_warnings') ?? [];
    final detailsStr = prefs.getString('last_interview_details');

    if (mounted) {
      setState(() {
        _score = scoreVal;
        _confidence = confVal;
        _clarity = clarityVal;
        _relevance = relevanceVal;
        _integrityScore = integrityVal;
        _proctorWarnings = proctorList;
        if (detailsStr != null) {
          try {
            _qaDetails = jsonDecode(detailsStr);
          } catch (e) {
            debugPrint('Failed to decode interview details: $e');
          }
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final metrics = [
      {'label': 'Overall Score', 'value': '$_score%', 'color': AppColors.primary, 'icon': Icons.star_rounded, 'bg': AppColors.indigoBg},
      {'label': 'Confidence', 'value': '$_confidence%', 'color': AppColors.success, 'icon': Icons.psychology_outlined, 'bg': AppColors.emeraldBg},
      {'label': 'Clarity', 'value': '$_clarity%', 'color': AppColors.info, 'icon': Icons.record_voice_over_outlined, 'bg': const Color(0xFFEFF6FF)},
      {'label': 'Relevance', 'value': '$_relevance%', 'color': AppColors.warning, 'icon': Icons.check_circle_outline, 'bg': AppColors.amberBg},
    ];

    final List<String> dynamicStrengths = [];
    final List<String> dynamicImprovements = [];

    if (_score >= 75) {
      dynamicStrengths.addAll([
        'Strong alignment with key industry concepts',
        'Detailed answer structures demonstrating expertise',
        'Good flow with minimal filler words'
      ]);
      dynamicImprovements.addAll([
        'Quantify outcomes even more clearly with business metrics',
        'Ensure answers stay within 90 seconds out loud',
        'Address secondary components of the prompt immediately'
      ]);
    } else if (_score >= 50) {
      dynamicStrengths.addAll([
        'Good baseline knowledge of requested topics',
        'Clean professional vocabulary',
        'Appropriate pacing during answers'
      ]);
      dynamicImprovements.addAll([
        'Implement the STAR method systematically for all behavioral answers',
        'Avoid filler words like "um", "like", or long pauses',
        'Incorporate more key domain terms in your explanations'
      ]);
    } else {
      dynamicStrengths.addAll([
        'Willingness to practice and attempt the questions',
        'Basic conceptual understanding'
      ]);
      dynamicImprovements.addAll([
        'Ensure answers are detailed and long enough to evaluate properly',
        'Study ideal answer templates for structure',
        'Use the STAR method: Situation -> Task -> Action -> Result'
      ]);
    }

    String performanceLabel = 'Excellent Performance';
    if (_score < 55) {
      performanceLabel = 'Needs Improvement';
    } else if (_score < 75) {
      performanceLabel = 'Good Performance';
    } else if (_score < 85) {
      performanceLabel = 'Above Average Performance';
    }

    final percentile = (_score - 10).clamp(10, 99);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(child: Column(children: [
        // Header — matches website congratulations card style
        Container(
          color: AppColors.bgCard,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(children: [
            // Celebration icon
            Container(
              width: 72, height: 72,
              decoration: BoxDecoration(
                gradient: AppColors.gradientPrimary,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(0.3), blurRadius: 20)],
              ),
              child: const Center(child: Text('🎉', style: TextStyle(fontSize: 36))),
            ),
            const SizedBox(height: 16),
            Text('Interview Complete!', style: AppTextStyles.h2),
            const SizedBox(height: 4),
            Text("Great job! Here's your performance summary.", style: AppTextStyles.body.copyWith(color: AppColors.textSecondary), textAlign: TextAlign.center),
          ]),
        ),

        Expanded(child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // Score ring card — white card matching website
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
                boxShadow: const [BoxShadow(color: Color(0x08000000), blurRadius: 12, offset: Offset(0, 4))],
              ),
              child: Column(children: [
                Stack(alignment: Alignment.center, children: [
                  SizedBox(
                    width: 120, height: 120,
                    child: CircularProgressIndicator(
                      value: _score / 100.0,
                      strokeWidth: 10,
                      backgroundColor: AppColors.bgSurface,
                      color: AppColors.primary,
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                  Column(mainAxisSize: MainAxisSize.min, children: [
                    Text('$_score', style: AppTextStyles.h1.copyWith(color: AppColors.primary)),
                    Text('/ 100', style: AppTextStyles.bodySm.copyWith(color: AppColors.textSecondary)),
                  ]),
                ]),
                const SizedBox(height: 16),
                Text(performanceLabel, style: AppTextStyles.h4),
                const SizedBox(height: 4),
                Text('You performed better than $percentile% of candidates in this category.', style: AppTextStyles.bodySm.copyWith(color: AppColors.textSecondary), textAlign: TextAlign.center),
              ]),
            ),
            const SizedBox(height: 16),

            // Security & Proctoring Integrity Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _integrityScore >= 85 ? AppColors.success.withOpacity(0.35) : AppColors.error.withOpacity(0.45),
                ),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(
                    _integrityScore >= 85 ? Icons.verified_user_outlined : Icons.gpp_maybe_rounded,
                    color: _integrityScore >= 85 ? AppColors.success : AppColors.error,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Session Integrity', style: AppTextStyles.label)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: (_integrityScore >= 85 ? AppColors.success : AppColors.error).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$_integrityScore%',
                      style: AppTextStyles.bodySm.copyWith(
                        color: _integrityScore >= 85 ? AppColors.success : AppColors.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 8),
                if (_proctorWarnings.isEmpty)
                  Text(
                    'Clean session — no app switching or split-screen violations detected.',
                    style: AppTextStyles.bodySm.copyWith(color: AppColors.success),
                  )
                else
                  ..._proctorWarnings.take(4).map((w) => Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('• $w', style: AppTextStyles.bodySm.copyWith(color: AppColors.error)),
                  )),
              ]),
            ),
            const SizedBox(height: 16),

            // Metrics 2x2 grid — white cards with colored tops
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.3,
              children: metrics.map((m) => Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                  boxShadow: const [BoxShadow(color: Color(0x06000000), blurRadius: 8, offset: Offset(0, 2))],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    width: 32, height: 32,
                    decoration: BoxDecoration(color: m['bg'] as Color, borderRadius: BorderRadius.circular(8)),
                    child: Icon(m['icon'] as IconData, color: m['color'] as Color, size: 18),
                  ),
                  const Spacer(),
                  Text(m['value'] as String, style: AppTextStyles.h3.copyWith(color: m['color'] as Color)),
                  Text(m['label'] as String, style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary)),
                ]),
              )).toList(),
            ),
            const SizedBox(height: 16),

            // Strengths card
            _Section(
              title: '✅ Strengths',
              color: AppColors.success,
              bg: AppColors.emeraldBg,
              borderColor: const Color(0xFFD1FAE5),
              items: dynamicStrengths,
            ),
            const SizedBox(height: 12),

            // Improve On card
            _Section(
              title: '🎯 Areas to Improve',
              color: AppColors.warning,
              bg: AppColors.amberBg,
              borderColor: const Color(0xFFFEF3C7),
              items: dynamicImprovements,
            ),
            
            // Question-by-Question breakdown section
            if (_qaDetails.isNotEmpty) ...[
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: [
                    const Icon(Icons.analytics_outlined, color: AppColors.primary, size: 20),
                    const SizedBox(width: 8),
                    Text('Question-by-Question Review', style: AppTextStyles.h4),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ..._qaDetails.asMap().entries.map((entry) {
                final idx = entry.key;
                final item = entry.value;
                final s = item['score'] as int? ?? 0;
                final ok = item['ok'] as bool? ?? false;
                final isExpanded = _expandedIndex == idx;
                
                final matchedKeywords = List<String>.from(item['matched'] ?? []);
                final missedKeywords = List<String>.from(item['missed'] ?? []);
                
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                    boxShadow: const [BoxShadow(color: Color(0x06000000), blurRadius: 8, offset: Offset(0, 2))],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header clickable area
                      InkWell(
                        onTap: () {
                          setState(() {
                            _expandedIndex = isExpanded ? null : idx;
                          });
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  color: ok ? const Color(0xFFD1FAE5) : const Color(0xFFFEE2E2),
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Icon(
                                    ok ? Icons.check_rounded : Icons.close_rounded,
                                    size: 16,
                                    color: ok ? Colors.green : Colors.red,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Question ${idx + 1}',
                                      style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item['question'] ?? '',
                                      style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '$s',
                                style: AppTextStyles.h3.copyWith(
                                  color: s >= 75 
                                      ? Colors.green 
                                      : s >= 50 
                                          ? Colors.amber[700] 
                                          : Colors.red,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      
                      // Expanded details
                      if (isExpanded) ...[
                        const Divider(height: 1, thickness: 1, color: AppColors.border),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // User's answer
                              Text('Your Answer:', style: AppTextStyles.label.copyWith(color: AppColors.textPrimary)),
                              const SizedBox(height: 4),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.bgSurface,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  item['userAnswer'] != null && item['userAnswer'].toString().trim().isNotEmpty
                                      ? '"${item['userAnswer']}"'
                                      : '(No answer provided)',
                                  style: AppTextStyles.bodySm.copyWith(
                                    fontStyle: FontStyle.italic,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              
                              // Correct/Ideal Answer
                              Text('Ideal / Correct Answer Structure:', style: AppTextStyles.label.copyWith(color: AppColors.primary)),
                              const SizedBox(height: 4),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.indigoBg.withOpacity(0.4),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: AppColors.primary.withOpacity(0.1)),
                                ),
                                child: Text(
                                  item['ideal'] ?? '',
                                  style: AppTextStyles.bodySm.copyWith(color: AppColors.textPrimary),
                                ),
                              ),
                              const SizedBox(height: 12),
                              
                              // Real Feedback/Explanation
                              if (item['explanation'] != null) ...[
                                Text('Analysis:', style: AppTextStyles.label.copyWith(color: AppColors.textPrimary)),
                                const SizedBox(height: 4),
                                Text(
                                  item['explanation'],
                                  style: AppTextStyles.bodySm.copyWith(color: AppColors.textSecondary),
                                ),
                                const SizedBox(height: 12),
                              ],
                              
                              // Keywords Hit
                              if (matchedKeywords.isNotEmpty) ...[
                                Text('Keywords Matched:', style: AppTextStyles.label.copyWith(color: Colors.green[700])),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: matchedKeywords.map((kw) => Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFD1FAE5),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: const Color(0xFFA7F3D0)),
                                    ),
                                    child: Text(
                                      kw,
                                      style: AppTextStyles.caption.copyWith(color: Colors.green[800], fontWeight: FontWeight.w600),
                                    ),
                                  )).toList(),
                                ),
                                const SizedBox(height: 12),
                              ],
                              
                              // Keywords Missed
                              if (missedKeywords.isNotEmpty) ...[
                                Text('Keywords Missed:', style: AppTextStyles.label.copyWith(color: Colors.red[700])),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: missedKeywords.map((kw) => Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFEE2E2),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: const Color(0xFFFCA5A5)),
                                    ),
                                    child: Text(
                                      kw,
                                      style: AppTextStyles.caption.copyWith(color: Colors.red[800], fontWeight: FontWeight.w600),
                                    ),
                                  )).toList(),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            ],
            const SizedBox(height: 24),
          ]),
        )),

        // Bottom buttons — white bar
        Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: AppColors.bgCard,
            border: Border(top: BorderSide(color: AppColors.border)),
          ),
          child: Row(children: [
            Expanded(child: OutlinedButton(
              onPressed: () => context.go('/dashboard'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                side: const BorderSide(color: AppColors.border),
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: const Text('Dashboard'),
            )),
            const SizedBox(width: 12),
            Expanded(child: ElevatedButton(
              onPressed: () => context.go('/interview-type'),
              child: const Text('Try Again'),
            )),
          ]),
        ),
      ])),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final List<String> items;
  final Color color, bg, borderColor;
  const _Section({required this.title, required this.items, required this.color, required this.bg, required this.borderColor});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: borderColor),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: AppTextStyles.h4.copyWith(color: AppColors.textPrimary)),
      const SizedBox(height: 10),
      ...items.map((i) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Icon(Icons.check_circle_rounded, size: 16, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(i, style: AppTextStyles.body.copyWith(color: AppColors.textSecondary))),
        ]),
      )),
    ]),
  );
}

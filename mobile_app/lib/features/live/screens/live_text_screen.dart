// lib/features/live/screens/live_text_screen.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../widgets/proctor_guard.dart';

import 'dart:convert';

class LiveTextScreen extends StatefulWidget {
  const LiveTextScreen({super.key});
  @override State<LiveTextScreen> createState() => _State();
}
class _State extends State<LiveTextScreen> {
  final _ctrl = TextEditingController();
  final _proctor = ProctorTracker();
  int _qIndex = 0;

  @override
  void initState() {
    super.initState();
    _proctor.start(onLimitExceeded: _handleProctorLimit);
    _proctor.addListener(_onProctorChanged);
  }

  void _onProctorChanged() {
    if (mounted) setState(() {});
  }

  void _handleProctorLimit() {
    Future.delayed(const Duration(seconds: 2), () async {
      if (!mounted) return;
      await Provider.of<AuthProvider>(context, listen: false).signOut();
      if (mounted) context.go('/login');
    });
  }
  final _questions = [
    'Tell me about yourself and your background.',
    'Why are you interested in this position?',
    'Describe a challenging project you worked on.',
    'How do you handle working under pressure?',
    'Where do you see yourself in 5 years?',
  ];
  final _idealAnswers = [
    'Present: Talk about your current role and key responsibilities. Past: Mention 1-2 relevant projects/roles showing growth. Future: Connect your skills to the specific goals of this role.',
    'Connect your skills and values to the company mission, target product, or market. Explain how the role fits your career trajectory and how you will bring immediate value.',
    'STAR Method: Situation (the scale/context), Task (your specific focus), Action (technical implementation, debugging, or alignment), Result (quantified metrics like 40% reduction, cost saved, team alignment).',
    'Prioritization: Break large tasks into smaller, manageable chunks. Communication: Keep stakeholders updated proactively. Mindset: Remain calm, logical, and focused on execution.',
    'Professional growth: Express passion for mastering your domain (e.g. becoming a senior/lead engineer). Contribution: Mention helping mentor juniors and taking ownership of key architectures.',
  ];
  final _answers = <String>[];

  List<String> _keywordsForQuestion(int index) {
    final keywords = [
      ['experience', 'background', 'engineer', 'developer', 'project', 'skills', 'work', 'graduated', 'university', 'code'],
      ['interest', 'growth', 'opportunity', 'company', 'role', 'impact', 'learn', 'team', 'excited', 'value'],
      ['challenge', 'problem', 'solved', 'resolved', 'code', 'bug', 'architecture', 'result', 'learned', 'team'],
      ['priority', 'prioritize', 'calm', 'communication', 'deadline', 'focus', 'task', 'delegate', 'break', 'manage'],
      ['grow', 'growth', 'future', 'career', 'senior', 'leader', 'leadership', 'skills', 'contribute', 'learn'],
    ];
    if (index >= keywords.length) return [];
    return keywords[index];
  }

  void _submit() {
    if (_ctrl.text.trim().isEmpty) return;
    _answers.add(_ctrl.text.trim());
    _ctrl.clear();
    if (_qIndex < _questions.length - 1) {
      setState(() => _qIndex++);
    } else {
      _finishInterview();
    }
  }

  Future<void> _finishInterview() async {
    if (_answers.isEmpty) {
      context.go('/dashboard');
      return;
    }
    
    // Calculate scores
    final evaluations = <Map<String, dynamic>>[];
    for (int i = 0; i < _answers.length; i++) {
      evaluations.add(_evaluateAnswer(i, _answers[i]));
    }
    
    final completedCount = evaluations.length;
    final avgScore = completedCount > 0 
        ? (evaluations.map((e) => e['score'] as int).reduce((a, b) => a + b) / completedCount).round()
        : 0;
    final avgConfidence = completedCount > 0
        ? (evaluations.map((e) => e['confidence'] as int).reduce((a, b) => a + b) / completedCount).round()
        : 0;
    final avgClarity = completedCount > 0
        ? (evaluations.map((e) => e['clarity'] as int).reduce((a, b) => a + b) / completedCount).round()
        : 0;
    final avgRelevance = completedCount > 0
        ? (evaluations.map((e) => e['relevance'] as int).reduce((a, b) => a + b) / completedCount).round()
        : 0;

    // Prepare Q&A details
    final List<Map<String, dynamic>> qaLog = [];
    for (int i = 0; i < _questions.length; i++) {
      final hasAnswer = i < _answers.length;
      final ans = hasAnswer ? _answers[i] : '';
      final eval = hasAnswer ? evaluations[i] : {
        'score': 0,
        'ok': false,
        'explanation': 'Skipped / No answer given.',
        'confidence': 0,
        'clarity': 0,
        'relevance': 0,
        'matched': <String>[],
        'missed': _keywordsForQuestion(i),
      };
      qaLog.add({
        'question': _questions[i],
        'userAnswer': ans,
        'score': eval['score'],
        'ok': eval['ok'],
        'explanation': eval['explanation'],
        'ideal': _idealAnswers[i],
        'confidence': eval['confidence'],
        'clarity': eval['clarity'],
        'relevance': eval['relevance'],
        'matched': eval['matched'],
        'missed': eval['missed'],
      });
    }
    
    // Save to SharedPreferences for FeedbackSummaryScreen
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('last_overall_score', avgScore);
    await prefs.setInt('last_confidence_score', avgConfidence);
    await prefs.setInt('last_clarity_score', avgClarity);
    await prefs.setInt('last_relevance_score', avgRelevance);
    await prefs.setString('last_interview_details', jsonEncode(qaLog));
    await prefs.setInt('last_integrity_score', _proctor.integrityScore);
    await prefs.setStringList('last_proctor_warnings', _proctor.warnings);
    
    // Sync telemetry to Firestore
    if (mounted) {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final cur = auth.progress ?? {};
      
      final prevCount = (cur['interviewsCompleted'] as num? ?? 0).toInt() + 1;
      final prevAvgStr = cur['avgScore']?.toString().split('/')[0] ?? '0';
      final prevAvg = int.tryParse(prevAvgStr) ?? 0;
      final newAvg = (((prevAvg * (prevCount - 1)) + avgScore) / prevCount).round();
      
      final totalPracticeSeconds = (cur['totalPracticeSeconds'] as num? ?? 0).toInt() + 120;
      
      final todayKey = DateTime.now().toIso8601String().substring(0, 10);
      final lastSessionDate = cur['lastSessionDate']?.toString();
      
      int streakDays = (cur['streakDays'] as num? ?? 0).toInt();
      if (lastSessionDate != todayKey) {
        if (lastSessionDate == null) {
          streakDays = 1;
        } else {
          final lastDate = DateTime.tryParse(lastSessionDate);
          if (lastDate != null) {
            final diff = DateTime.now().difference(lastDate).inDays;
            if (diff == 1) {
              streakDays += 1;
            } else if (diff > 1) {
              streakDays = 1;
            }
          } else {
            streakDays = 1;
          }
        }
      }
      
      final List<dynamic> scoreTrend = List.from(cur['scoreTrend'] ?? []);
      scoreTrend.add({'name': 'Session $prevCount', 'score': avgScore});
      if (scoreTrend.length > 6) {
        scoreTrend.removeAt(0);
      }
      
      final skillStats = Map<String, dynamic>.from(cur['skillStats'] ?? {});
      const skillKey = 'frontend';
      final prevSkill = skillStats[skillKey] as Map<String, dynamic>? ?? {'total': 0, 'scoreSum': 0};
      skillStats[skillKey] = {
        'total': (prevSkill['total'] as num? ?? 0).toInt() + 1,
        'scoreSum': (prevSkill['scoreSum'] as num? ?? 0).toInt() + avgScore,
      };
      
      final List<dynamic> recentActivity = List.from(cur['recentActivity'] ?? []);
      recentActivity.insert(0, {
        'title': _questions[0],
        'date': 'Just now',
        'score': avgScore,
        'type': 'Text',
      });
      if (recentActivity.length > 10) {
        recentActivity.removeLast();
      }
      
      final newProgress = {
        'interviewsCompleted': prevCount,
        'avgScore': '$newAvg/100',
        'totalPracticeSeconds': totalPracticeSeconds,
        'streakDays': streakDays,
        'lastSessionDate': todayKey,
        'scoreTrend': scoreTrend,
        'skillStats': skillStats,
        'recentActivity': recentActivity,
      };
      
      await auth.updateProgress(newProgress);
    }
    
    if (mounted) {
      context.go('/feedback-summary');
    }
  }

  Map<String, dynamic> _evaluateAnswer(int questionIndex, String answer) {
    final trimmed = answer.trim();
    if (trimmed.length < 5) {
      return {
        'score': 10,
        'ok': false,
        'explanation': 'Answer is too short or empty.',
        'confidence': 10,
        'clarity': 10,
        'relevance': 10,
        'matched': <String>[],
        'missed': _keywordsForQuestion(questionIndex),
      };
    }

    final words = trimmed.split(RegExp(r'\s+'));
    if (words.length == 1 && trimmed.length > 15) {
      return {
        'score': 15,
        'ok': false,
        'explanation': 'The answer appears to be gibberish or a single extremely long word.',
        'confidence': 15,
        'clarity': 10,
        'relevance': 10,
        'matched': <String>[],
        'missed': _keywordsForQuestion(questionIndex),
      };
    }

    final lower = trimmed.toLowerCase();
    final list = _keywordsForQuestion(questionIndex);
    final matched = <String>[];
    final missed = <String>[];
    for (final word in list) {
      if (lower.contains(word)) {
        matched.add(word);
      } else {
        missed.add(word);
      }
    }

    final ratio = list.isEmpty ? 0.0 : matched.length / list.length;
    int keywordScore = (ratio * 65).round();

    int lengthBonus = 0;
    if (words.length >= 35) {
      lengthBonus = 20;
    } else if (words.length >= 15) {
      lengthBonus = 15;
    } else if (words.length >= 5) {
      lengthBonus = 10;
    }

    final starIndicators = ['situation', 'task', 'action', 'result', 'because', 'first', 'then', 'finally', 'solved', 'impacted', 'learned', 'outcome'];
    int starCount = 0;
    for (final word in starIndicators) {
      if (lower.contains(word)) starCount++;
    }
    int starBonus = (starCount * 2).clamp(0, 10);

    int score = (keywordScore + lengthBonus + starBonus + 10).clamp(10, 98);

    final confidentWords = ['led', 'solved', 'designed', 'managed', 'successfully', 'confident', 'created', 'achieved', 'improved'];
    int confMatches = 0;
    for (final w in confidentWords) {
      if (lower.contains(w)) confMatches++;
    }
    int confidence = (50 + (words.length * 0.4) + (confMatches * 4)).round().clamp(20, 98);

    final fillers = ['um', 'like', 'uh', 'you know', 'basically', 'actually'];
    int fillerCount = 0;
    for (final f in fillers) {
      if (lower.contains(f)) fillerCount++;
    }
    int clarity = (98 - (fillerCount * 6) - (words.length < 5 ? 30 : 0)).clamp(20, 98);

    int relevance = (ratio * 100).round().clamp(10, 98);

    final ok = score >= 50;
    String explanation = '';
    if (score < 40) {
      explanation = 'The answer is too brief or irrelevant. It missed key concepts such as: ${missed.join(", ")}. Try to expand your answers using the STAR method.';
    } else if (score < 70) {
      explanation = 'Good start, but you could detail your actions more. You matched keywords: ${matched.join(", ")}. Missed: ${missed.join(", ")}.';
    } else {
      explanation = 'Excellent! Strong answer structure covering key concepts: ${matched.join(", ")}.';
    }

    return {
      'score': score,
      'ok': ok,
      'explanation': explanation,
      'confidence': confidence,
      'clarity': clarity,
      'relevance': relevance,
      'matched': matched,
      'missed': missed,
    };
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.bg,
    body: SafeArea(child: Column(children: [
      // Header
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        color: AppColors.bgCard,
        child: Row(children: [
          Container(width: 36, height: 36, decoration: BoxDecoration(color: AppColors.error.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
            child: const Center(child: Text('🔴', style: TextStyle(fontSize: 14)))),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Live Interview', style: AppTextStyles.label.copyWith(color: AppColors.error)),
            Text('Question ${_qIndex + 1} of ${_questions.length}', style: AppTextStyles.bodySm.copyWith(color: AppColors.textSecondary)),
          ])),
          TextButton(onPressed: _finishInterview, child: Text('End', style: AppTextStyles.label.copyWith(color: AppColors.error))),
        ]),
      ),
      LinearProgressIndicator(value: (_qIndex + 1) / _questions.length, backgroundColor: AppColors.border, color: AppColors.primary, minHeight: 3),
      ProctorStatusBanner(tracker: _proctor),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: AppColors.bgCard, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.primary.withOpacity(0.3))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(width: 32, height: 32, decoration: BoxDecoration(gradient: const LinearGradient(colors: [AppColors.primary, AppColors.violet]), borderRadius: BorderRadius.circular(10)),
                    child: const Center(child: Text('AI', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)))),
                  const SizedBox(width: 10),
                  Text('AInterview AI', style: AppTextStyles.label.copyWith(color: AppColors.primaryLight)),
                ]),
                const SizedBox(height: 12),
                Text(_questions[_qIndex], style: AppTextStyles.bodyLg),
              ]),
            ),
            if (_answers.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('Previous answers:', style: AppTextStyles.label),
              const SizedBox(height: 8),
              ..._answers.asMap().entries.map((e) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: AppColors.success.withOpacity(0.05), borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.success.withOpacity(0.2))),
                child: Text('Q${e.key + 1}: ${e.value}', style: AppTextStyles.bodySm.copyWith(color: AppColors.textSecondary)),
              )),
            ],
          ]),
        ),
      ),
      // Input area
      Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(color: AppColors.bgCard, border: Border(top: BorderSide(color: AppColors.border))),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _ctrl,
              style: AppTextStyles.body,
              maxLines: 4, minLines: 1,
              decoration: const InputDecoration(hintText: 'Type your answer...', border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12)))),
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            onTap: _submit,
            child: Container(
              width: 48, height: 48,
              decoration: BoxDecoration(gradient: const LinearGradient(colors: [AppColors.primary, AppColors.violet]), borderRadius: BorderRadius.circular(14),
                boxShadow: [BoxShadow(color: AppColors.primary.withOpacity(0.4), blurRadius: 12, offset: const Offset(0, 4))]),
              child: Icon(_qIndex < _questions.length - 1 ? Icons.send : Icons.done_all, color: Colors.white, size: 20),
            ),
          ),
        ]),
      ),
    ])),
  );
  @override void dispose() { _proctor.removeListener(_onProctorChanged); _proctor.dispose(); _ctrl.dispose(); super.dispose(); }
}

// lib/features/live/screens/live_voice_screen.dart
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:camera/camera.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import '../../../features/auth/providers/auth_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../widgets/proctor_guard.dart';

import 'dart:convert';

class LiveVoiceScreen extends StatefulWidget {
  const LiveVoiceScreen({super.key});
  @override State<LiveVoiceScreen> createState() => _State();
}

class _State extends State<LiveVoiceScreen> with SingleTickerProviderStateMixin {
  bool _recording = false;
  late AnimationController _ctrl;
  late Animation<double> _pulse;

  // Real device integrations
  String _format = 'voice';
  CameraController? _cameraController;
  bool _isCameraInitialized = false;

  late stt.SpeechToText _speech;
  bool _isSpeechInitialized = false;
  final _answerCtrl = TextEditingController();
  final _proctor = ProctorTracker();

  // Question progression state (matching live_text_screen.dart)
  int _qIndex = 0;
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

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true);
    _pulse = Tween<double>(begin: 1.0, end: 1.2).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
    
    _speech = stt.SpeechToText();
    _proctor.start(onLimitExceeded: _handleProctorLimit);
    _proctor.addListener(_onProctorChanged);
    _loadFormatAndInitDevices();
  }

  void _onProctorChanged() {
    if (mounted) setState(() {});
  }

  void _handleProctorLimit() {
    if (_recording) {
      _speech.stop();
    }
    Future.delayed(const Duration(seconds: 2), () async {
      if (!mounted) return;
      await Provider.of<AuthProvider>(context, listen: false).signOut();
      if (mounted) context.go('/login');
    });
  }

  Future<void> _loadFormatAndInitDevices() async {
    final prefs = await SharedPreferences.getInstance();
    final savedFormat = prefs.getString('selected_interview_format') ?? 'voice';
    
    if (mounted) {
      setState(() {
        _format = savedFormat;
      });
    }

    // Initialize speech recognition
    try {
      bool available = await _speech.initialize(
        onStatus: (status) => debugPrint('Speech status: $status'),
        onError: (error) => debugPrint('Speech error: $error'),
      );
      if (mounted) {
        setState(() {
          _isSpeechInitialized = available;
        });
      }
    } catch (e) {
      debugPrint('Speech initialization failed: $e');
    }

    // Initialize camera preview if user chose Video format
    if (savedFormat == 'video') {
      try {
        final cameras = await availableCameras();
        if (cameras.isNotEmpty) {
          final frontCamera = cameras.firstWhere(
            (c) => c.lensDirection == CameraLensDirection.front,
            orElse: () => cameras.first,
          );
          _cameraController = CameraController(
            frontCamera,
            ResolutionPreset.medium,
            enableAudio: false,
          );
          await _cameraController!.initialize();
          if (mounted) {
            setState(() {
              _isCameraInitialized = true;
            });
          }
        }
      } catch (e) {
        debugPrint('Camera initialization failed: $e');
      }
    }
  }

  Future<void> _toggleRecording() async {
    if (_recording) {
      await _speech.stop();
      if (mounted) {
        setState(() {
          _recording = false;
        });
      }
    } else {
      if (_isSpeechInitialized) {
        if (mounted) {
          setState(() {
            _recording = true;
            _answerCtrl.clear();
          });
        }
        await _speech.listen(
          onResult: (result) {
            if (mounted) {
              setState(() {
                _answerCtrl.text = result.recognizedWords;
              });
            }
          },
        );
      } else {
        // Fallback if Speech API is unavailable on this device
        if (mounted) {
          setState(() {
            _recording = true;
            _answerCtrl.clear();
          });
        }
      }
    }
  }

  void _submitAnswer() {
    final text = _answerCtrl.text.trim();
    if (text.isEmpty) return;
    
    _answers.add(text);
    if (_qIndex < _questions.length - 1) {
      if (mounted) {
        setState(() {
          _qIndex++;
          _answerCtrl.clear();
        });
      }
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
      final skillKey = _format == 'video' || _format == 'voice' ? 'behavioral' : 'frontend';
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
        'type': _format == 'video' ? 'Video' : _format == 'voice' ? 'Voice' : 'Text',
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
  void dispose() {
    _proctor.removeListener(_onProctorChanged);
    _proctor.dispose();
    _cameraController?.dispose();
    _speech.stop();
    _ctrl.dispose();
    _answerCtrl.dispose();
    super.dispose();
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
          Container(
            width: 36, height: 36, 
            decoration: BoxDecoration(
              color: AppColors.error.withOpacity(0.15), 
              borderRadius: BorderRadius.circular(10)
            ),
            child: Center(
              child: Text(
                _format == 'video' ? '📹' : '🎤', 
                style: const TextStyle(fontSize: 14)
              )
            )
          ),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              _format == 'video' ? 'Live Video Interview' : 'Live Voice Interview', 
              style: AppTextStyles.label.copyWith(color: AppColors.error)
            ),
            Text(
              'Question ${_qIndex + 1} of ${_questions.length}', 
              style: AppTextStyles.bodySm.copyWith(color: AppColors.textSecondary)
            ),
          ])),
          TextButton(
            onPressed: _finishInterview, 
            child: Text('End', style: AppTextStyles.label.copyWith(color: AppColors.error))
          ),
        ]),
      ),
      LinearProgressIndicator(
        value: (_qIndex + 1) / _questions.length, 
        backgroundColor: AppColors.border, 
        color: AppColors.primary, 
        minHeight: 3
      ),
      ProctorStatusBanner(tracker: _proctor),
      
      Expanded(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 24),
              // Camera Preview Box (Video Mode only)
              if (_format == 'video') ...[
                Center(
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.primary, width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withOpacity(0.3),
                          blurRadius: 15,
                          spreadRadius: 2,
                        )
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(21),
                      child: _isCameraInitialized && _cameraController != null
                          ? CameraPreview(_cameraController!)
                          : Container(
                              color: Colors.black87,
                              child: const Center(
                                child: CircularProgressIndicator(color: AppColors.primary),
                              ),
                            ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
              
              // Interview Question
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  _questions[_qIndex],
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              
              const SizedBox(height: 28),
              
              // Editable Transcription and Keyboard input fallback
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withOpacity(0.1)),
                  ),
                  child: TextField(
                    controller: _answerCtrl,
                    maxLines: 4,
                    minLines: 2,
                    enabled: !_recording,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 15,
                      color: Colors.white,
                    ),
                    decoration: InputDecoration(
                      hintText: _recording 
                        ? 'Listening and transcribing...' 
                        : 'Tap the mic to speak, or type your answer here directly...',
                      hintStyle: TextStyle(
                        color: Colors.white.withOpacity(0.3),
                        fontSize: 14,
                        fontStyle: FontStyle.italic,
                      ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.all(12),
                    ),
                    onChanged: (val) {
                      setState(() {});
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      
      Padding(padding: const EdgeInsets.all(40), child: Column(children: [
        GestureDetector(
          onTap: _toggleRecording,
          child: _recording
              ? ScaleTransition(
                  scale: _pulse,
                  child: Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.error.withOpacity(0.15),
                          border: Border.all(color: AppColors.error, width: 2)),
                      child: const Icon(Icons.mic, color: AppColors.error, size: 44)),
                )
              : Container(
                  width: 100,
                  height: 100,
                  decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [AppColors.primary, AppColors.violet])),
                  child: const Icon(Icons.mic_none, color: Colors.white, size: 44)),
        ),
        const SizedBox(height: 16),
        Text(_recording ? 'Listening...' : 'Tap to speak', style: AppTextStyles.body.copyWith(color: _recording ? AppColors.error : AppColors.textSecondary)),
        const SizedBox(height: 24),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          GestureDetector(
            onTap: _toggleRecording,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: _recording 
                    ? [AppColors.error, const Color(0xFFDC2626)] 
                    : [AppColors.primary, AppColors.violet]
                ), 
                borderRadius: BorderRadius.circular(30)
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(_recording ? Icons.stop : Icons.mic, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Text(_recording ? 'Stop Recording' : 'Start Recording', style: AppTextStyles.button),
              ]),
            ),
          ),
          // Show Next/Submit button only when recording is stopped AND user has spoken or typed something
          if (!_recording && _answerCtrl.text.trim().isNotEmpty) ...[
            const SizedBox(width: 16),
            GestureDetector(
              onTap: _submitAnswer,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.success, 
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.success.withOpacity(0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 3)
                    )
                  ]
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                    _qIndex < _questions.length - 1 ? 'Next' : 'Submit', 
                    style: AppTextStyles.button
                  ),
                  const SizedBox(width: 6),
                  const Icon(Icons.arrow_forward, color: Colors.white, size: 16),
                ]),
              ),
            ),
          ],
        ]),
      ])),
    ])),
  );
}

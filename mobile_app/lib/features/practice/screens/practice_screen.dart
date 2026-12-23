// lib/features/practice/screens/practice_screen.dart
// Matches website PracticeScreens — Practice Hub header, hacks, mock tests, and searchable question bank
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../home/widgets/bottom_nav.dart';

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key});

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  String _filter = 'All';
  String _searchQuery = '';
  final _searchController = TextEditingController();

  final _categories = ['All', 'Behavioral', 'React', 'System Design', 'Algorithms', 'Full Stack'];

  final _hacks = const [
    { 'icon': '⭐', 'title': 'STAR Method', 'tip': 'Always structure behavioral answers: Situation → Task → Action → Result. Keeps answers clear and concise.' },
    { 'icon': '🔢', 'title': 'Quantify Everything', 'tip': 'Replace "I improved performance" with "I improved performance by 40%, reducing load time from 3s to 1.8s".' },
    { 'icon': '🪞', 'title': 'Mirror JD Keywords', 'tip': 'Copy exact words from the job description into your answers — ATS and interviewers both reward this.' },
    { 'icon': '❓', 'title': 'Clarify Before You Answer', 'tip': 'For any system design or vague question, ask 1-2 clarifying questions first. It shows seniority.' },
    { 'icon': '🎯', 'title': 'Prepare 5 Core Stories', 'tip': 'Have 5 strong STAR stories that cover: leadership, failure, conflict, impact, and collaboration. Reuse them.' },
    { 'icon': '🤝', 'title': 'Close with Questions', 'tip': 'Always end with 2-3 thoughtful questions. "What does success look like in 90 days?" is a killer.' },
  ];

  final _mockTests = const [
    { 'company': 'Google', 'role': 'Frontend SWE', 'time': '45m', 'qs': 5, 'diff': 'Hard', 'colors': [Colors.blue, Colors.indigo], 'emoji': '🔵', 'topics': ['React', 'System Design', 'Algorithms'] },
    { 'company': 'Amazon', 'role': 'SDE-2', 'time': '60m', 'qs': 6, 'diff': 'Hard', 'colors': [Colors.orange, Colors.amber], 'emoji': '📦', 'topics': ['Leadership', 'System Design', 'Behavioral'] },
    { 'company': 'Meta', 'role': 'PM', 'time': '50m', 'qs': 5, 'diff': 'Medium', 'colors': [Colors.blue, Colors.cyan], 'emoji': '📘', 'topics': ['Metrics', 'Product Sense', 'Execution'] },
    { 'company': 'Startup', 'role': 'Full Stack', 'time': '30m', 'qs': 4, 'diff': 'Medium', 'colors': [Colors.green, Colors.teal], 'emoji': '🚀', 'topics': ['React', 'Node.js', 'Behavioral'] },
    { 'company': 'Microsoft', 'role': 'SWE', 'time': '45m', 'qs': 5, 'diff': 'Medium', 'colors': [Colors.lightBlue, Colors.blue], 'emoji': '🪟', 'topics': ['OOP', 'Algorithms', 'Behavioral'] },
    { 'company': 'Netflix', 'role': 'Senior SWE', 'time': '60m', 'qs': 5, 'diff': 'Hard', 'colors': [Colors.red, Colors.redAccent], 'emoji': '🎬', 'topics': ['System Design', 'Culture Fit', 'Technical'] },
  ];

  final _questions = const [
    { 'q': 'Tell me about a time you failed. What did you learn from it?', 'cat': 'Behavioral', 'diff': 'Medium' },
    { 'q': 'Describe a time you led a team through a major challenge. What was your approach?', 'cat': 'Behavioral', 'diff': 'Hard' },
    { 'q': 'How do you handle disagreement with your manager? Give me a specific example.', 'cat': 'Behavioral', 'diff': 'Medium' },
    { 'q': 'Explain useState vs useReducer in React. When do you choose each?', 'cat': 'React', 'diff': 'Medium' },
    { 'q': 'How would you prevent unnecessary re-renders in a large React component tree?', 'cat': 'React', 'diff': 'Hard' },
    { 'q': 'What are common pitfalls of the useEffect dependency array?', 'cat': 'React', 'diff': 'Medium' },
    { 'q': 'Design a URL shortener like bit.ly at scale.', 'cat': 'System Design', 'diff': 'Hard' },
    { 'q': 'Design Twitter\'s feed for 300M daily users. How do you handle celebrities with 50M+ followers?', 'cat': 'System Design', 'diff': 'Hard' },
    { 'q': 'How would you design a distributed rate limiter across multiple servers?', 'cat': 'System Design', 'diff': 'Hard' },
    { 'q': 'Find all pairs in an array that sum to a target value. What is the optimal approach?', 'cat': 'Algorithms', 'diff': 'Medium' },
    { 'q': 'Explain dynamic programming and how you recognize when to use it.', 'cat': 'Algorithms', 'diff': 'Hard' },
    { 'q': 'How do you handle auth and authorization in a full-stack web app?', 'cat': 'Full Stack', 'diff': 'Medium' },
    { 'q': 'Describe your approach to designing a well-structured REST API.', 'cat': 'Full Stack', 'diff': 'Medium' },
    { 'q': 'How would you implement real-time features like live notifications in a web app?', 'cat': 'Full Stack', 'diff': 'Hard' },
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _questions.where((q) {
      final matchesFilter = _filter == 'All' || q['cat'] == _filter;
      final matchesSearch = q['q']!.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchesFilter && matchesSearch;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: CustomScrollView(
        slivers: [
          // App bar matching website style
          SliverAppBar(
            backgroundColor: AppColors.bgCard,
            pinned: true,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, color: AppColors.textPrimary, size: 20),
              onPressed: () => context.pop(),
            ),
            title: Text('Practice Hub', style: AppTextStyles.h3),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 1, color: AppColors.border),
            ),
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 🎯 Practice Hub Header Card (gradient matching web violet/indigo)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7C3AED), Color(0xFF6D28D9), Color(0xFF4F46E5)],
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF7C3AED).withOpacity(0.2),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: const [
                            Text('🎯', style: TextStyle(fontSize: 28)),
                            SizedBox(width: 8),
                            Text(
                              'Practice Hub',
                              style: TextStyle(fontFamily: 'Inter', color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Mock tests, interview hacks, and real-time voice feedback.',
                          style: TextStyle(fontFamily: 'Inter', color: Color(0xFFDDD6FE), fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // ⚡ Interview Hacks Header
                  Row(
                    children: const [
                      Icon(Icons.bolt, color: Colors.amber, size: 20),
                      SizedBox(width: 6),
                      Text(
                        'Interview Hacks',
                        style: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Hacks Horizontal Slider
                  SizedBox(
                    height: 110,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _hacks.length,
                      itemBuilder: (context, idx) {
                        final h = _hacks[idx];
                        return Container(
                          width: 260,
                          margin: const EdgeInsets.only(right: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.border),
                            boxShadow: const [BoxShadow(color: Color(0x04000000), blurRadius: 8, offset: Offset(0, 2))],
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(h['icon']!, style: const TextStyle(fontSize: 22)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      h['title']!,
                                      style: AppTextStyles.bodySm.copyWith(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                    ),
                                    const SizedBox(height: 4),
                                    Expanded(
                                      child: Text(
                                        h['tip']!,
                                        style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary, height: 1.3),
                                        overflow: TextOverflow.ellipsis,
                                        maxLines: 3,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 24),

                  // 🎯 Mock Tests Header
                  Row(
                    children: const [
                      Icon(Icons.track_changes, color: AppColors.primary, size: 20),
                      SizedBox(width: 6),
                      Text(
                        'Mock Tests',
                        style: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Mock Tests Horizontal Slider
                  SizedBox(
                    height: 170,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _mockTests.length,
                      itemBuilder: (context, idx) {
                        final m = _mockTests[idx];
                        final colors = m['colors'] as List<Color>;
                        final topics = m['topics'] as List<String>;
                        final diff = m['diff'] as String;

                        return Container(
                          width: 280,
                          margin: const EdgeInsets.only(right: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.border),
                            boxShadow: const [BoxShadow(color: Color(0x06000000), blurRadius: 8, offset: Offset(0, 2))],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                height: 3,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(colors: colors),
                                  borderRadius: BorderRadius.circular(1.5),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Text(m['emoji'] as String, style: const TextStyle(fontSize: 22)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${m['company']} — ${m['role']}',
                                          style: AppTextStyles.body.copyWith(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          '${m['time']} · ${m['qs']} questions',
                                          style: AppTextStyles.caption.copyWith(color: AppColors.textMuted),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 4,
                                runSpacing: 4,
                                children: topics
                                    .map((t) => Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: AppColors.bgSurface,
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Text(t, style: AppTextStyles.caption.copyWith(fontSize: 10, color: AppColors.textSecondary)),
                                        ))
                                    .toList(),
                              ),
                              const Spacer(),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  _Chip(
                                    diff,
                                    diff == 'Hard' ? AppColors.error : AppColors.warning,
                                    diff == 'Hard' ? AppColors.roseBg : AppColors.amberBg,
                                  ),
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      minimumSize: Size.zero,
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                      backgroundColor: AppColors.primary,
                                    ),
                                    onPressed: () => context.push('/interview-type'),
                                    child: Text(
                                      'Start Mock',
                                      style: AppTextStyles.caption.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 28),

                  // 📖 Question Bank Header
                  Row(
                    children: const [
                      Icon(Icons.book_outlined, color: Colors.green, size: 20),
                      SizedBox(width: 6),
                      Text(
                        'Question Bank',
                        style: TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Search Bar TextField
                  TextField(
                    controller: _searchController,
                    onChanged: (val) {
                      setState(() {
                        _searchQuery = val;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search questions...',
                      prefixIcon: const Icon(Icons.search, color: AppColors.textMuted),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, color: AppColors.textMuted),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                });
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Horizontal Category selector chips
                  SizedBox(
                    height: 48,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _categories.length,
                      itemBuilder: (context, idx) {
                        final cat = _categories[idx];
                        final isSelected = _filter == cat;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0, bottom: 8.0),
                          child: ChoiceChip(
                            label: Text(cat),
                            selected: isSelected,
                            onSelected: (selected) {
                              setState(() {
                                _filter = cat;
                              });
                            },
                            selectedColor: AppColors.primary,
                            backgroundColor: Colors.white,
                            labelStyle: TextStyle(
                              fontFamily: 'Inter',
                              color: isSelected ? Colors.white : AppColors.textSecondary,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              fontSize: 13,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(color: isSelected ? AppColors.primary : AppColors.border),
                            ),
                            showCheckmark: false,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Question list matching filtered list
                  if (filtered.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32.0),
                        child: Column(
                          children: const [
                            Icon(Icons.find_in_page_outlined, color: AppColors.textMuted, size: 40),
                            SizedBox(height: 8),
                            Text('No matching questions found', style: TextStyle(color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                    )
                  else
                    ...filtered.map((item) {
                      final q = item['q']!;
                      final cat = item['cat']!;
                      final diff = item['diff']!;

                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                          boxShadow: const [BoxShadow(color: Color(0x06000000), blurRadius: 8, offset: Offset(0, 2))],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                _Chip(cat, AppColors.primary, AppColors.indigoBg),
                                const SizedBox(width: 8),
                                _Chip(
                                  diff,
                                  diff == 'Hard' ? AppColors.error : AppColors.warning,
                                  diff == 'Hard' ? AppColors.roseBg : AppColors.amberBg,
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              q,
                              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  minimumSize: const Size.fromHeight(40),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () => context.push('/interview-type'),
                                child: Text(
                                  'Practice Answer',
                                  style: AppTextStyles.bodySm.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                ],
              ),
            ),
          ),
          const SliverPadding(padding: EdgeInsets.only(bottom: 100)),
        ],
      ),
      bottomNavigationBar: const AppBottomNav(currentIndex: 1),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color, bg;
  const _Chip(this.label, this.color, this.bg);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: AppTextStyles.caption.copyWith(color: color, fontWeight: FontWeight.w800, fontSize: 11)),
    );
  }
}

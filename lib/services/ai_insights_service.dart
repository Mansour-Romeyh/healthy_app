import 'package:example1/screens/ai/ai_insights_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../providers/auth_provider.dart';
import '../../providers/habit_provider.dart';
import '../../models/daily_log_model.dart';
import '../../services/ai_insights_service.dart';

class AIInsightsScreen extends StatefulWidget {
  const AIInsightsScreen({super.key});

  @override
  State<AIInsightsScreen> createState() => _AIInsightsScreenState();
}

class _AIInsightsScreenState extends State<AIInsightsScreen> {
  final AIInsightsService _aiService = AIInsightsService();
  AIInsights? _insights;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _generateInsights();
  }

  Future<void> _generateInsights() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final authProvider = context.read<AuthProvider>();
      final habitProvider = context.read<HabitProvider>();

      if (authProvider.user == null) {
        throw Exception('يجب تسجيل الدخول أولاً');
      }

      // Load recent logs (last 7 days)
      final logs = await _loadRecentLogs(authProvider.user!.uid);

      // Calculate overall completion rate
      final overallRate = _calculateCompletionRate(logs);

      // Generate insights
      final insights = await _aiService.generateInsights(
        habits: habitProvider.habits,
        recentLogs: logs,
        overallCompletionRate: overallRate,
      );

      if (mounted) {
        setState(() {
          _insights = insights;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().contains('يجب تسجيل')
              ? e.toString()
              : 'حدث خطأ في التحليل. حاول مرة أخرى.';
          _isLoading = false;
        });
      }
    }
  }

  Future<List<DailyLogModel>> _loadRecentLogs(String userId) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('dailyLogs')
        .where('userId', isEqualTo: userId)
        .get();

    final weekAgo = DateTime.now().subtract(const Duration(days: 7));

    return snapshot.docs
        .map((doc) {
          try {
            return DailyLogModel.fromFirestore(doc);
          } catch (_) {
            return null;
          }
        })
        .whereType<DailyLogModel>()
        .where((log) => log.date.isAfter(weekAgo))
        .toList();
  }

  double _calculateCompletionRate(List<DailyLogModel> logs) {
    if (logs.isEmpty) return 0;
    return logs.map((log) => log.completionRate).reduce((a, b) => a + b) /
        logs.length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('التحليل الذكي'),
        actions: [
          if (!_isLoading)
            IconButton(
              icon: const Icon(Icons.refresh_rounded),
              onPressed: _generateInsights,
              tooltip: 'تحديث',
            ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('جاري التحليل...', style: TextStyle(fontSize: 16)),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
              const SizedBox(height: 16),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: _generateInsights,
                icon: const Icon(Icons.refresh),
                label: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
    }

    if (_insights == null) {
      return const Center(child: Text('لا توجد بيانات'));
    }

    return RefreshIndicator(
      onRefresh: _generateInsights,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _buildAIBadge(),
          const SizedBox(height: 24),
          if (_insights!.recommendedHabits.isNotEmpty) ...[
            _buildRecommendedHabitsCardLarge(),
            const SizedBox(height: 24),
          ],
          _buildSummaryCard(),
          const SizedBox(height: 16),
          _buildMotivationCard(),
          if (_insights!.strengths.isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildStrengthsCard(),
          ],
          if (_insights!.improvements.isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildImprovementsCard(),
          ],
          if (_insights!.suggestions.isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildSuggestionsCard(),
          ],
          const SizedBox(height: 24),
          _buildDisclaimer(),
        ],
      ),
    );
  }

  Widget _buildAIBadge() {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.purple[700]!, Colors.blue[700]!],
          ),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.purple.withOpacity(0.3),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.psychology_rounded, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            const Text(
              'تحليل ذكي',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard() {
    return _buildCard(
      title: 'الملخص',
      icon: Icons.assessment_rounded,
      color: Colors.blue,
      child: Text(
        _insights!.summary,
        style: const TextStyle(fontSize: 15, height: 1.5),
      ),
    );
  }

  Widget _buildMotivationCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.pink[50]!, Colors.purple[50]!],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.pink[100]!),
      ),
      child: Row(
        children: [
          Icon(Icons.favorite_rounded, color: Colors.pink[400], size: 28),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              _insights!.motivation,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.pink[900],
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStrengthsCard() {
    return _buildCard(
      title: 'نقاط القوة',
      icon: Icons.emoji_events_rounded,
      color: Colors.green,
      child: Column(
        children: _insights!.strengths
            .map(
              (item) => _buildListItem(
                item,
                Icons.check_circle_rounded,
                Colors.green,
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildImprovementsCard() {
    return _buildCard(
      title: 'فرص التحسين',
      icon: Icons.trending_up_rounded,
      color: Colors.orange,
      child: Column(
        children: _insights!.improvements
            .map(
              (item) =>
                  _buildListItem(item, Icons.lightbulb_rounded, Colors.orange),
            )
            .toList(),
      ),
    );
  }

  Widget _buildSuggestionsCard() {
    return _buildCard(
      title: 'نصائح عملية',
      icon: Icons.tips_and_updates_rounded,
      color: Colors.purple,
      child: Column(
        children: _insights!.suggestions
            .asMap()
            .entries
            .map((e) => _buildNumberedItem(e.key + 1, e.value))
            .toList(),
      ),
    );
  }

  Widget _buildRecommendedHabitsCardLarge() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.teal[400]!, Colors.blue[400]!],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.teal.withOpacity(0.4),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'عادات مقترحة لك',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'بناءً على تحليل أدائك',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Habits List
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
            ),
            child: Column(
              children: _insights!.recommendedHabits
                  .asMap()
                  .entries
                  .map((entry) => _buildLargeHabitItem(entry.value, entry.key))
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLargeHabitItem(RecommendedHabit habit, int index) {
    final colors = [
      [Colors.purple[400]!, Colors.purple[50]!],
      [Colors.orange[400]!, Colors.orange[50]!],
      [Colors.pink[400]!, Colors.pink[50]!],
      [Colors.blue[400]!, Colors.blue[50]!],
    ];

    final colorPair = colors[index % colors.length];

    return Container(
      margin: EdgeInsets.only(
        bottom: index < _insights!.recommendedHabits.length - 1 ? 16 : 0,
      ),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colorPair[1],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colorPair[0].withOpacity(0.3), width: 2),
        boxShadow: [
          BoxShadow(
            color: colorPair[0].withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorPair[0],
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: colorPair[0].withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.local_fire_department_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  habit.name,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: colorPair[0].withOpacity(0.9),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.info_rounded, size: 18, color: Colors.grey[600]),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    habit.reason,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[800],
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard({
    required String title,
    required IconData icon,
    required Color color,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Icon(icon, color: color, size: 24),
                const SizedBox(width: 12),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.all(16), child: child),
        ],
      ),
    );
  }

  Widget _buildListItem(String text, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNumberedItem(int number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: Colors.purple,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '$number',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHabitItem(RecommendedHabit habit) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.teal[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.teal[200]!),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.teal[100],
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.star_rounded, color: Colors.teal[700], size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  habit.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  habit.reason,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[700],
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDisclaimer() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: Colors.grey[600]),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'التحليل مبني على بياناتك وليس بديلاً للاستشارة المهنية',
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey[700],
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

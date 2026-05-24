import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import '../providers/auth_provider.dart';
import '../providers/mood_provider.dart';
import '../utils/theme.dart';

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthProvider>();
      context.read<MoodProvider>().fetchMoodSummary(auth.userId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final mood = context.watch<MoodProvider>();
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Progress')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Generate Report Button
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppTheme.primary, Color(0xFF9C8FFF)],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.auto_awesome_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Weekly Progress Report',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Get an AI-generated summary of your week',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.8),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: mood.isLoading
                        ? null
                        : () => context.read<MoodProvider>().generateReport(
                            auth.userId,
                          ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: mood.isLoading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              'Generate Report →',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Latest Report
            if (mood.latestReport != null) ...[
              const Text(
                'Latest Report',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.primary.withOpacity(0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          color: AppTheme.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'AI Generated Summary',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppTheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      mood.latestReport!['report'] ?? '',
                      style: const TextStyle(height: 1.6),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
            ],

            // Mood Summary
            if (mood.summary != null) ...[
              const Text(
                'Mood Overview',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              _MoodSummaryCard(summary: mood.summary!),
              const SizedBox(height: 20),

              // Mood Chart
              if ((mood.summary!['mood_counts'] as Map?)?.isNotEmpty ==
                  true) ...[
                const Text(
                  'Mood Distribution',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                _MoodChart(
                  moodCounts: Map<String, dynamic>.from(
                    mood.summary!['mood_counts'] as Map,
                  ),
                ),
                const SizedBox(height: 20),
              ],

              // Top Emotions
              if ((mood.summary!['top_emotions'] as Map?)?.isNotEmpty ==
                  true) ...[
                const Text(
                  'Common Emotions',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 12),
                _TopEmotions(
                  emotions: Map<String, dynamic>.from(
                    mood.summary!['top_emotions'] as Map,
                  ),
                ),
              ],
            ],

            // Empty state
            if (mood.summary == null && !mood.isLoading)
              Center(
                child: Column(
                  children: [
                    const SizedBox(height: 40),
                    const Icon(
                      Icons.bar_chart_rounded,
                      size: 48,
                      color: AppTheme.textSecondary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No data yet',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Start logging your mood to see progress',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ── Mood Summary Card ──────────────────────────────────────────────────────
class _MoodSummaryCard extends StatelessWidget {
  final Map<String, dynamic> summary;
  const _MoodSummaryCard({required this.summary});

  @override
  Widget build(BuildContext context) {
    final total = summary['total_entries'] ?? 0;
    final moodMap = Map<String, dynamic>.from(
      summary['mood_counts'] as Map? ?? {},
    );
    final positive = moodMap['positive'] ?? 0;
    final negative = moodMap['negative'] ?? 0;
    final neutral = moodMap['none'] ?? 0;

    return Row(
      children: [
        _StatCard(
          label: 'Total\nCheck-ins',
          value: '$total',
          color: AppTheme.primary,
        ),
        const SizedBox(width: 12),
        _StatCard(
          label: 'Positive\nDays',
          value: '$positive',
          color: AppTheme.success,
        ),
        const SizedBox(width: 12),
        _StatCard(
          label: 'Difficult\nDays',
          value: '$negative',
          color: AppTheme.error,
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Mood Chart ─────────────────────────────────────────────────────────────
class _MoodChart extends StatelessWidget {
  final Map<String, dynamic> moodCounts;
  const _MoodChart({required this.moodCounts});

  @override
  Widget build(BuildContext context) {
    final total = moodCounts.values.fold<int>(0, (sum, v) => sum + (v as int));
    if (total == 0) return const SizedBox.shrink();

    final sections = <PieChartSectionData>[];
    final colors = {
      'positive': AppTheme.success,
      'negative': AppTheme.error,
      'none': AppTheme.warning,
    };

    moodCounts.forEach((key, value) {
      final pct = (value as int) / total * 100;
      sections.add(
        PieChartSectionData(
          value: pct,
          color: colors[key] ?? AppTheme.primary,
          title: '${pct.toStringAsFixed(0)}%',
          titleStyle: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          radius: 80,
        ),
      );
    });

    return Container(
      height: 200,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: PieChart(
              PieChartData(
                sections: sections,
                centerSpaceRadius: 30,
                sectionsSpace: 2,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Legend(color: AppTheme.success, label: 'Positive'),
              const SizedBox(height: 8),
              _Legend(color: AppTheme.error, label: 'Negative'),
              const SizedBox(height: 8),
              _Legend(color: AppTheme.warning, label: 'Neutral'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 13)),
      ],
    );
  }
}

// ── Top Emotions ───────────────────────────────────────────────────────────
class _TopEmotions extends StatelessWidget {
  final Map<String, dynamic> emotions;
  const _TopEmotions({required this.emotions});

  @override
  Widget build(BuildContext context) {
    final maxVal = emotions.values.fold<int>(0, (m, v) => v as int > m ? v : m);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: emotions.entries.map((e) {
          final pct = maxVal > 0 ? (e.value as int) / maxVal : 0.0;
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      e.key.replaceAll('_', ' '),
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                    Text(
                      '${e.value}x',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: pct,
                    backgroundColor: AppTheme.primary.withOpacity(0.1),
                    valueColor: const AlwaysStoppedAnimation(AppTheme.primary),
                    minHeight: 8,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

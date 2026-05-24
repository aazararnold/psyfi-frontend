import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/mood_provider.dart';
import '../models/mood_model.dart';
import '../utils/theme.dart';
import 'package:intl/intl.dart';

class MoodScreen extends StatefulWidget {
  const MoodScreen({super.key});

  @override
  State<MoodScreen> createState() => _MoodScreenState();
}

class _MoodScreenState extends State<MoodScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthProvider>();
      context.read<MoodProvider>().fetchMoodHistory(auth.userId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final mood = context.watch<MoodProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mood Tracker'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            onPressed: () => _showLogMoodSheet(context),
          ),
        ],
      ),
      body: mood.isLoading
          ? const Center(child: CircularProgressIndicator())
          : mood.entries.isEmpty
          ? _buildEmptyState()
          : _buildMoodList(mood.entries),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showLogMoodSheet(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Log Mood'),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.secondary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(30),
            ),
            child: const Icon(
              Icons.mood_rounded,
              size: 48,
              color: AppTheme.secondary,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'No mood entries yet',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            'Start tracking how you feel each day',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => _showLogMoodSheet(context),
            child: const Text('Log First Mood'),
          ),
        ],
      ),
    );
  }

  Widget _buildMoodList(List<MoodEntry> entries) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: entries.length,
      itemBuilder: (ctx, i) => _MoodCard(entry: entries[i]),
    );
  }

  void _showLogMoodSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _LogMoodSheet(),
    );
  }
}

// ── Mood Card ──────────────────────────────────────────────────────────────
class _MoodCard extends StatelessWidget {
  final MoodEntry entry;
  const _MoodCard({required this.entry});

  @override
  Widget build(BuildContext context) {
    final color = entry.mood == 'positive'
        ? AppTheme.success
        : entry.mood == 'negative'
        ? AppTheme.error
        : AppTheme.warning;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          // Emoji
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: Text(
                entry.moodEmoji,
                style: const TextStyle(fontSize: 24),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      entry.mood.capitalize(),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: color,
                      ),
                    ),
                    Text(
                      DateFormat('MMM d, h:mm a').format(entry.timestamp),
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
                if (entry.emotions.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 4,
                    children: entry.emotions
                        .map(
                          (e) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              e.replaceAll('_', ' '),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppTheme.primary,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
                if (entry.note.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    entry.note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  entry.source == 'chat' ? '💬 From chat' : '✏️ Manual entry',
                  style: TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Log Mood Sheet ─────────────────────────────────────────────────────────
class _LogMoodSheet extends StatefulWidget {
  const _LogMoodSheet();

  @override
  State<_LogMoodSheet> createState() => _LogMoodSheetState();
}

class _LogMoodSheetState extends State<_LogMoodSheet> {
  String? _selectedMood;
  final List<String> _selectedEmotions = [];
  final _noteCtrl = TextEditingController();

  final moods = [
    {
      'label': 'Positive',
      'value': 'positive',
      'emoji': '😊',
      'color': AppTheme.success,
    },
    {
      'label': 'Neutral',
      'value': 'none',
      'emoji': '😐',
      'color': AppTheme.warning,
    },
    {
      'label': 'Negative',
      'value': 'negative',
      'emoji': '😔',
      'color': AppTheme.error,
    },
  ];

  final emotions = [
    'sadness',
    'anxiety_fear',
    'anger',
    'shame_guilt',
    'joy_contentment',
    'love_care',
    'neutral',
  ];

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_selectedMood == null) return;
    final auth = context.read<AuthProvider>();
    await context.read<MoodProvider>().logMood(
      userId: auth.userId,
      mood: _selectedMood!,
      emotions: _selectedEmotions,
      note: _noteCtrl.text.trim(),
      source: 'manual',
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        24,
        24,
        24,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),

            const Text(
              'How are you feeling?',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 20),

            // Mood selection
            Row(
              children: moods.map((m) {
                final selected = _selectedMood == m['value'];
                final color = m['color'] as Color;
                return Expanded(
                  child: GestureDetector(
                    onTap: () =>
                        setState(() => _selectedMood = m['value'] as String),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        color: selected ? color : color.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: selected ? color : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            m['emoji'] as String,
                            style: const TextStyle(fontSize: 28),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            m['label'] as String,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: selected ? Colors.white : color,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),

            const Text(
              'Emotions (optional)',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: emotions.map((e) {
                final selected = _selectedEmotions.contains(e);
                return GestureDetector(
                  onTap: () => setState(() {
                    selected
                        ? _selectedEmotions.remove(e)
                        : _selectedEmotions.add(e);
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppTheme.primary
                          : AppTheme.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      e.replaceAll('_', ' '),
                      style: TextStyle(
                        fontSize: 13,
                        color: selected ? Colors.white : AppTheme.primary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 20),

            // Note
            TextField(
              controller: _noteCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Add a note (optional)...',
                labelText: 'Note',
              ),
            ),
            const SizedBox(height: 24),

            // Save button
            ElevatedButton(
              onPressed: _selectedMood == null ? null : _save,
              child: const Text('Save Entry'),
            ),
          ],
        ),
      ),
    );
  }
}

// Extension
extension StringExtension on String {
  String capitalize() =>
      isEmpty ? this : '${this[0].toUpperCase()}${substring(1)}';
}

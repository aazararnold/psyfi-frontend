import 'package:flutter/material.dart';
import '../models/mood_model.dart';
import '../services/api_service.dart';

class MoodProvider extends ChangeNotifier {
  List<MoodEntry>       _entries      = [];
  Map<String, dynamic>? _summary;
  Map<String, dynamic>? _latestReport;
  bool                  _isLoading    = false;
  String?               _error;

  List<MoodEntry>       get entries      => _entries;
  Map<String, dynamic>? get summary      => _summary;
  Map<String, dynamic>? get latestReport => _latestReport;
  bool                  get isLoading    => _isLoading;
  String?               get error        => _error;

  // ── Log Mood ─────────────────────────────────────────────────────────
  Future<void> logMood({
    required String userId,
    required String mood,
    List<String> emotions = const [],
    String note = '',
    String source = 'manual',
  }) async {
    try {
      await ApiService.logMood(
        userId:   userId,
        mood:     mood,
        emotions: emotions,
        note:     note,
        source:   source,
      );

      // Add to local list
      _entries.insert(0, MoodEntry(
        id:        DateTime.now().millisecondsSinceEpoch.toString(),
        userId:    userId,
        mood:      mood,
        emotions:  emotions,
        note:      note,
        source:    source,
        timestamp: DateTime.now(),
      ));
      notifyListeners();
    } catch (e) {
      _error = 'Failed to log mood';
      notifyListeners();
    }
  }

  // ── Fetch Mood History ────────────────────────────────────────────────
  Future<void> fetchMoodHistory(String userId) async {
    _isLoading = true;
    _error     = null;
    notifyListeners();

    try {
      final data = await ApiService.getMoodHistory(userId);
      _entries   = (data['entries'] as List)
          .map((e) => MoodEntry.fromJson(e))
          .toList();
    } catch (e) {
      _error = 'Failed to load mood history';
    }

    _isLoading = false;
    notifyListeners();
  }

  // ── Fetch Mood Summary ────────────────────────────────────────────────
  Future<void> fetchMoodSummary(String userId) async {
    try {
      _summary = await ApiService.getMoodSummary(userId);
      notifyListeners();
    } catch (e) {
      _error = 'Failed to load mood summary';
      notifyListeners();
    }
  }

  // ── Generate Progress Report ──────────────────────────────────────────
  Future<void> generateReport(String userId) async {
    _isLoading = true;
    notifyListeners();

    try {
      _latestReport = await ApiService.generateProgressReport(userId);
    } catch (e) {
      _error = 'Failed to generate report';
    }

    _isLoading = false;
    notifyListeners();
  }
}
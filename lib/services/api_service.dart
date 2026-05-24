import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String _prefsBaseUrlKey = 'api_base_url';
  static const String defaultBaseUrl = 'http://localhost:8000';

  static String _baseUrl = defaultBaseUrl;
  static String get baseUrl => _baseUrl;

  static String get wsBaseUrl {
    if (baseUrl.startsWith('https://')) {
      return baseUrl.replaceFirst('https://', 'wss://');
    }
    if (baseUrl.startsWith('http://')) {
      return baseUrl.replaceFirst('http://', 'ws://');
    }
    return 'ws://$baseUrl';
  }

  static Future<void> loadBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString(_prefsBaseUrlKey);
    if (savedUrl != null && savedUrl.isNotEmpty) {
      _baseUrl = _normalizeBaseUrl(savedUrl);
    }
  }

  static Future<void> setBaseUrl(String url) async {
    final normalized = _normalizeBaseUrl(url);
    _baseUrl = normalized;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsBaseUrlKey, normalized);
  }

  static String _normalizeBaseUrl(String url) {
    var normalized = url.trim();
    if (normalized.isEmpty) return defaultBaseUrl;

    if (!normalized.startsWith('http://') &&
        !normalized.startsWith('https://')) {
      normalized = 'http://$normalized';
    }

    if (normalized.endsWith('/')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }

    return normalized;
  }

  // ── Chat ────────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> sendMessage({
    required String message,
    required String userId,
    String? sessionId,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/chat'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'message': message,
        'user_id': userId,
        'session_id': sessionId,
      }),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to send message: ${response.statusCode}');
    }
  }

  // ── Chat History ──────────────────────────────────────────────────────
  static Future<List<Map<String, dynamic>>> getHistory(String sessionId) async {
    final response = await http.get(Uri.parse('$baseUrl/history/$sessionId'));

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return List<Map<String, dynamic>>.from(data['messages']);
    } else {
      throw Exception('Failed to get history');
    }
  }

  // ── Mood ──────────────────────────────────────────────────────────────
  static Future<void> logMood({
    required String userId,
    required String mood,
    List<String> emotions = const [],
    String note = '',
    String source = 'manual',
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/mood'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'user_id': userId,
        'mood': mood,
        'emotions': emotions,
        'note': note,
        'source': source,
      }),
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to log mood');
    }
  }

  static Future<Map<String, dynamic>> getMoodHistory(
    String userId, {
    int limit = 30,
  }) async {
    final response = await http.get(
      Uri.parse('$baseUrl/mood/$userId?limit=$limit'),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to get mood history');
    }
  }

  static Future<Map<String, dynamic>> getMoodSummary(String userId) async {
    final response = await http.get(Uri.parse('$baseUrl/mood/$userId/summary'));

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to get mood summary');
    }
  }

  // ── Progress Report ───────────────────────────────────────────────────
  static Future<Map<String, dynamic>> generateProgressReport(
    String userId,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/progress/$userId/generate'),
      headers: {'Content-Type': 'application/json'},
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to generate report');
    }
  }

  static Future<Map<String, dynamic>> getProgressReports(String userId) async {
    final response = await http.get(Uri.parse('$baseUrl/progress/$userId'));

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception('Failed to get reports');
    }
  }

  // ── Feedback ──────────────────────────────────────────────────────────
  static Future<void> submitFeedback({
    required String responseId,
    required String sessionId,
    required String userId,
    required String message,
    required String response,
    required int feedback,
  }) async {
    final res = await http.post(
      Uri.parse('$baseUrl/feedback'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'response_id': responseId,
        'session_id': sessionId,
        'user_id': userId,
        'message': message,
        'response': response,
        'feedback': feedback,
      }),
    );

    if (res.statusCode != 200) {
      throw Exception('Failed to submit feedback');
    }
  }

  // ── Health Check ──────────────────────────────────────────────────────
  static Future<bool> checkHealth() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}

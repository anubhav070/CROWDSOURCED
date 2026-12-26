import 'dart:convert';
import 'dart:core';
import 'package:http/http.dart' as http;

class ApiService {
  // Emulator ke liye: 'http://10.0.2.2:8000'
  // Real Android phone (Realme) ke liye: laptop ka Wi-Fi IPv4 daalo (ipconfig se)
  static const String baseUrl = 'http://10.0.2.2:8000';

  /// 1. Health Check (GET /)
  static Future<bool> checkHealth() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/'))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return data['status'] == 'ok';
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  /// 2. AI Classify Complaint (POST /ai/classify)
  /// Returns: {category, department, priority, priority_score, confidence}
  static Future classifyComplaint({
    required String description,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/ai/classify'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'description': description}),
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw Exception('AI classify failed (${response.statusCode}): ${response.body}');
  }

  /// 3. Haversine Distance & 50m Duplicate Check (POST /geo/distance)
  /// Returns: {distance_km, is_duplicate_50m, within_5km}
  static Future checkDistance({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) async {
    final response = await http
        .post(
          Uri.parse('$baseUrl/geo/distance'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'lat1': lat1,
            'lon1': lon1,
            'lat2': lat2,
            'lon2': lon2,
          }),
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    throw Exception('Distance check failed (${response.statusCode}): ${response.body}');
  }
}

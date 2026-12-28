import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class ApiService {
 static const baseUrl = String.fromEnvironment(
  'CIVIC_API_URL',
  defaultValue: 'https://civi-6e23.onrender.com',
);

  static Future<http.Response> _request(String method, String path, [Map<String, dynamic>? data]) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('Sign in again.');
    final token = await user.getIdToken();
    final request = http.Request(method, Uri.parse('$baseUrl/civic$path'));
    request.headers['Authorization'] = 'Bearer $token';
    request.headers['Content-Type'] = 'application/json';
    if (data != null) request.body = jsonEncode(data);
    final client = http.Client();
    try {
      final response = await client.send(request).then(http.Response.fromStream).timeout(Duration(seconds: path=='/complaints'||path.startsWith('/ai/')||path.endsWith('/submit')?90:45));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        String message = 'Server error (${response.statusCode}).';
        try {
          final detail = jsonDecode(response.body)['detail'];
          if (detail is String) message = detail;
          if (detail is List) message = 'Check all required fields and try again.';
        } catch (_) {}
        throw Exception(message);
      }
      return response;
    } on TimeoutException {
      throw Exception('Server response timed out. Check the complaint list; retrying the same new-report form uses the same request ID.');
    } on http.ClientException {
      throw Exception('Cannot connect to Civic server. Check your network and backend URL.');
    } finally { client.close(); }
  }
  static Future<dynamic> get(String path) async => jsonDecode((await _request('GET',path)).body);
  static Future<dynamic> post(String path, Map<String,dynamic> data) async => jsonDecode((await _request('POST',path,data)).body);
  static Future<dynamic> put(String path, Map<String,dynamic> data) async => jsonDecode((await _request('PUT',path,data)).body);
  static Future<void> delete(String path) async { await _request('DELETE',path); }
  static Future<Uint8List> complaintPhoto(String id, String kind) async =>
    (await _request('GET','/complaints/${Uri.encodeComponent(id)}/photo/$kind')).bodyBytes;
  static Future<Uint8List> photo(String id, Map<String,dynamic> location) async =>
    (await _request('POST','/community/$id/photo',location)).bodyBytes;
}

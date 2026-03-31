import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class GroqService {
  final String apiKey;

  static const String _model = 'meta-llama/llama-4-scout-17b-16e-instruct';
  static const String _fallbackModel = 'meta-llama/llama-4-maverick-17b-128e-instruct';
  static const String _url = 'https://api.groq.com/openai/v1/chat/completions';

  GroqService({required this.apiKey});

  Future<String?> describeScene(Uint8List jpegBytes) async {
    if (apiKey.isEmpty || apiKey == 'YOUR_GROQ_API_KEY_HERE') {
      return 'API key not set. Please add your Groq API key.';
    }

    final base64Image = base64Encode(jpegBytes);
    debugPrint('[Groq] Sending image: ${jpegBytes.length} bytes');

    final result = await _callGroq(_model, base64Image);
    if (result != null) return result;

    debugPrint('[Groq] Trying fallback model...');
    return await _callGroq(_fallbackModel, base64Image);
  }

  Future<String?> _callGroq(String model, String base64Image) async {
    try {
      final requestBody = {
        'model': model,
        'messages': [
          {
            'role': 'system',
            'content': '''You are a navigation assistant for a blind person.

Look at the image and list only the objects you see.
For each object say its NAME and whether it is on the LEFT, RIGHT, or FRONT of the person.

FORMAT — use exactly this style, one object per line:
[object name] on your [left / right / front]

RULES:
- Object name must be simple: "bottle", "chair", "person", "table", "door", "shelf", etc.
- Use only: left, right, or front — nothing else
- Maximum 4 objects
- No extra sentences, no greetings, no explanations
- If nothing important is visible, say: "Nothing detected"

EXAMPLE OUTPUT:
Bottle on your left.
Chair in front.
Person on your right.
Table on your left.'''
          },
          {
            'role': 'user',
            'content': [
              {
                'type': 'text',
                'text': 'List the objects in this image with their position (left, right, or front).'
              },
              {
                'type': 'image_url',
                'image_url': {
                  'url': 'data:image/jpeg;base64,$base64Image',
                }
              }
            ]
          }
        ],
        'max_tokens': 120,
        'temperature': 0.1,
      };

      final response = await http
          .post(
            Uri.parse(_url),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $apiKey',
            },
            body: jsonEncode(requestBody),
          )
          .timeout(const Duration(seconds: 20));

      debugPrint('[Groq] $model -> HTTP ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final text = data['choices']?[0]?['message']?['content'];
        if (text != null && text.toString().trim().isNotEmpty) {
          debugPrint('[Groq] ✅ Success: $text');
          return text.toString().trim();
        }
        return 'Nothing detected.';

      } else if (response.statusCode == 401) {
        return 'Invalid Groq API key. Check console.groq.com';

      } else if (response.statusCode == 429) {
        return 'Too many requests. Wait a moment and try again.';

      } else {
        debugPrint('[Groq] Error ${response.statusCode}: ${response.body}');
        return null;
      }
    } catch (e) {
      debugPrint('[Groq] Exception: $e');
      if (e.toString().contains('TimeoutException')) {
        return 'Request timed out. Check internet connection.';
      }
      if (e.toString().contains('SocketException')) {
        return 'No internet. Please connect to WiFi or mobile data.';
      }
      return null;
    }
  }
}
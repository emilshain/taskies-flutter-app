import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/models.dart';

class AiException implements Exception {
  final String message;
  AiException(this.message);
  @override
  String toString() => message;
}

typedef ToolCallback = Future<Map<String, dynamic>> Function(
    String name, Map<String, dynamic> args);
typedef TextCallback = void Function(String fullTextSoFar);

/// Minimal Gemini REST client: streaming chat, function calling, model listing.
/// Uses a bring-your-own API key; nothing is proxied through Taskies servers.
class GeminiService {
  GeminiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const String baseUrl = 'https://generativelanguage.googleapis.com/v1beta';

  /// Runs a full chat turn (including tool rounds) and streams the assistant text.
  /// Returns the final assistant text.
  Future<String> chat({
    required String apiKey,
    required String model,
    required String systemPrompt,
    required List<ChatMessage> history,
    required List<Map<String, dynamic>> tools,
    required ToolCallback onTool,
    required List<String> toolLog,
    required TextCallback onText,
    int maxToolRounds = 5,
  }) async {
    final key = apiKey.trim();
    if (key.isEmpty) {
      throw AiException('No Gemini API key yet. Add one in Settings → AI provider.');
    }
    final contents = <Map<String, dynamic>>[
      for (final m in history)
        if (m.text.trim().isNotEmpty)
          {
            'role': m.role == 'user' ? 'user' : 'model',
            'parts': [
              {'text': m.text}
            ],
          }
    ];
    // Gemini wants the first content to come from the user.
    while (contents.isNotEmpty && contents.first['role'] != 'user') {
      contents.removeAt(0);
    }
    if (contents.isEmpty) {
      throw AiException('Nothing to send.');
    }

    var finalText = '';
    for (var round = 0; round < maxToolRounds; round++) {
      final roundResult = await _streamRound(
        apiKey: key,
        model: model,
        systemPrompt: systemPrompt,
        contents: contents,
        tools: tools,
        onDelta: (delta, live) {
          final base = finalText.isEmpty ? '' : '$finalText\n\n';
          onText('$base$live$delta');
        },
      );
      final roundText = roundResult.text.trim();
      if (roundText.isNotEmpty) {
        finalText = finalText.isEmpty ? roundText : '$finalText\n\n$roundText';
        onText(finalText);
      }
      if (roundResult.functionCalls.isEmpty) {
        return finalText;
      }

      // Execute each requested tool and feed results back to the model.
      final modelParts = <Map<String, dynamic>>[];
      if (roundResult.text.trim().isNotEmpty) {
        modelParts.add({'text': roundResult.text});
      }
      final responseParts = <Map<String, dynamic>>[];
      for (final call in roundResult.functionCalls) {
        modelParts.add({'functionCall': {'name': call.name, 'args': call.args}});
        Map<String, dynamic> result;
        try {
          result = await onTool(call.name, call.args);
        } catch (e) {
          result = {'ok': false, 'error': e.toString()};
        }
        toolLog.add('${call.name}: ${_short(result)}');
        responseParts.add({
          'functionResponse': {
            'name': call.name,
            'response': {'result': result},
          }
        });
      }
      contents.add({'role': 'model', 'parts': modelParts});
      contents.add({'role': 'user', 'parts': responseParts});
    }
    return finalText.isEmpty
        ? 'I reached the action limit for one message. Please try again.'
        : finalText;
  }

  Future<_RoundResult> _streamRound({
    required String apiKey,
    required String model,
    required String systemPrompt,
    required List<Map<String, dynamic>> contents,
    required List<Map<String, dynamic>> tools,
    required void Function(String delta, String liveText) onDelta,
  }) async {
    final uri = Uri.parse('$baseUrl/models/$model:streamGenerateContent?alt=sse&key=$apiKey');
    final body = <String, dynamic>{
      'systemInstruction': {
        'parts': [
          {'text': systemPrompt}
        ]
      },
      'contents': contents,
      'generationConfig': {'temperature': 0.85, 'maxOutputTokens': 1200},
    };
    if (tools.isNotEmpty) {
      body['tools'] = [
        {'functionDeclarations': tools}
      ];
    }

    http.StreamedResponse response;
    try {
      final request = http.Request('POST', uri)
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode(body);
      response = await _client.send(request).timeout(const Duration(seconds: 45));
    } on TimeoutException {
      throw AiException('The AI took too long to answer. Check your connection and try again.');
    } catch (e) {
      throw AiException('Could not reach Gemini. Check your internet connection. ($e)');
    }

    if (response.statusCode != 200) {
      final text = await response.stream.bytesToString();
      throw AiException(_friendlyError(response.statusCode, text));
    }

    final textBuf = StringBuffer();
    final calls = <_FunctionCall>[];
    final lines = response.stream.transform(utf8.decoder).transform(const LineSplitter());
    await for (final line in lines) {
      final trimmed = line.trim();
      if (!trimmed.startsWith('data:')) continue;
      final payload = trimmed.substring(5).trim();
      if (payload.isEmpty || payload == '[DONE]') continue;
      Map<String, dynamic> json;
      try {
        json = jsonDecode(payload) as Map<String, dynamic>;
      } catch (_) {
        continue;
      }
      final feedback = json['promptFeedback'];
      if (feedback is Map && feedback['blockReason'] != null) {
        throw AiException('The model blocked this request (${feedback['blockReason']}).');
      }
      final candidates = json['candidates'];
      if (candidates is! List || candidates.isEmpty) continue;
      final candidate = candidates.first as Map<String, dynamic>;
      final content = candidate['content'];
      if (content is! Map) continue;
      final parts = content['parts'];
      if (parts is! List) continue;
      for (final rawPart in parts) {
        if (rawPart is! Map) continue;
        final part = rawPart as Map<String, dynamic>;
        final t = part['text'];
        if (t is String && t.isNotEmpty) {
          textBuf.write(t);
          onDelta(t, textBuf.toString());
        }
        final fc = part['functionCall'];
        if (fc is Map) {
          final name = fc['name'] as String? ?? '';
          final args = fc['args'];
          if (name.isNotEmpty) {
            calls.add(_FunctionCall(
              name,
              args is Map ? Map<String, dynamic>.from(args) : <String, dynamic>{},
            ));
          }
        }
      }
    }
    return _RoundResult(textBuf.toString(), calls);
  }

  /// Lists Gemini models that support generateContent.
  Future<List<String>> listModels(String apiKey) async {
    final uri = Uri.parse('$baseUrl/models?pageSize=200&key=${apiKey.trim()}');
    final resp = await _client.get(uri).timeout(const Duration(seconds: 20));
    if (resp.statusCode != 200) {
      throw AiException(_friendlyError(resp.statusCode, resp.body));
    }
    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    final models = <String>[];
    for (final m in (json['models'] as List? ?? const [])) {
      final map = m as Map<String, dynamic>;
      final name = (map['name'] as String? ?? '').replaceFirst('models/', '');
      final methods = (map['supportedGenerationMethods'] as List? ?? const []).cast<String>();
      if (!methods.contains('generateContent')) continue;
      final lower = name.toLowerCase();
      if (!lower.startsWith('gemini')) continue;
      if (lower.contains('embedding') || lower.contains('tts') || lower.contains('aqa') || lower.contains('native-audio')) {
        continue;
      }
      models.add(name);
    }
    models.sort();
    return models;
  }

  String _friendlyError(int status, String body) {
    String detail = '';
    try {
      final j = jsonDecode(body) as Map<String, dynamic>;
      detail = (j['error']?['message'] as String?) ?? '';
    } catch (_) {
      detail = body.length > 200 ? body.substring(0, 200) : body;
    }
    switch (status) {
      case 400:
        return 'Gemini rejected the request. Check your API key and model. $detail';
      case 401:
      case 403:
        return 'Gemini refused the API key. Check the key in Settings → AI provider. $detail';
      case 404:
        return 'That Gemini model was not found. Pick another model in Settings. $detail';
      case 429:
        return 'Gemini rate limit reached (free tier). Wait a minute and try again. $detail';
      case 500:
      case 503:
        return 'Gemini is busy right now. Try again in a moment.';
      default:
        return 'Gemini error ($status). $detail';
    }
  }

  String _short(Map<String, dynamic> result) {
    final s = jsonEncode(result);
    return s.length > 140 ? '${s.substring(0, 140)}…' : s;
  }
}

class _FunctionCall {
  final String name;
  final Map<String, dynamic> args;
  _FunctionCall(this.name, this.args);
}

class _RoundResult {
  final String text;
  final List<_FunctionCall> functionCalls;
  _RoundResult(this.text, this.functionCalls);
}

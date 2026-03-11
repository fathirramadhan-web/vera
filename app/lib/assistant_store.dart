import 'package:shared_preferences/shared_preferences.dart';

/// Saran, draft, dan riwayat chat asisten disimpan lokal (spec §7/§8).
/// Tidak mengirim data ke server.
class AssistantStore {
  static const _suggestions = 'assistant_suggestions';
  static const _draft = 'assistant_draft';
  static const _lastChat = 'assistant_last_chat';
  static const _aiKey = 'assistant_openrouter_key';
  static const _aiModel = 'assistant_openrouter_model';
  static const _maxSuggestions = 10;

  static Future<({String apiKey, String model})> loadAiConfig() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      apiKey: prefs.getString(_aiKey) ?? '',
      model: prefs.getString(_aiModel) ?? 'openrouter/free',
    );
  }

  static Future<void> saveAiConfig({String? apiKey, String? model}) async {
    final prefs = await SharedPreferences.getInstance();
    if (apiKey != null) {
      if (apiKey.trim().isEmpty) {
        await prefs.remove(_aiKey);
      } else {
        await prefs.setString(_aiKey, apiKey.trim());
      }
    }
    if (model != null && model.trim().isNotEmpty) {
      await prefs.setString(_aiModel, model.trim());
    }
  }

  static Future<List<String>> suggestions() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_suggestions) ?? const [];
  }

  static Future<List<String>> addSuggestion(String text) async {
    final q = text.trim();
    if (q.isEmpty) return suggestions();
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_suggestions) ?? <String>[];
    list.remove(q);
    list.insert(0, q);
    final trimmed = list.take(_maxSuggestions).toList();
    await prefs.setStringList(_suggestions, trimmed);
    return trimmed;
  }

  static Future<void> saveDraft(String text) async {
    final prefs = await SharedPreferences.getInstance();
    if (text.trim().isEmpty) {
      await prefs.remove(_draft);
    } else {
      await prefs.setString(_draft, text);
    }
  }

  static Future<String?> loadDraft() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_draft);
  }

  static Future<void> saveLastChat(List<Map<String, dynamic>> chat) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _lastChat,
      chat.map((m) {
        final srcs = (m['sources'] as List?)?.join('\u0001') ?? '';
        return '${m['q']}\u0000${m['a']}\u0000$srcs';
      }).toList(),
    );
  }

  static Future<List<Map<String, dynamic>>> loadLastChat() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_lastChat) ?? const []).map((s) {
      final parts = s.split('\u0000');
      final srcs = parts.length > 2 && parts[2].isNotEmpty ? parts[2].split('\u0001') : <String>[];
      return <String, dynamic>{
        'q': parts.first,
        'a': parts.length > 1 ? parts[1] : '',
        'sources': srcs,
      };
    }).toList();
  }
}

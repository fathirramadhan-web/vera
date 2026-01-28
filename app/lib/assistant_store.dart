import 'package:shared_preferences/shared_preferences.dart';

/// Saran, draft, dan riwayat chat asisten disimpan lokal (spec §7/§8).
/// Tidak mengirim data ke server.
class AssistantStore {
  static const _suggestions = 'assistant_suggestions';
  static const _draft = 'assistant_draft';
  static const _lastChat = 'assistant_last_chat';
  static const _maxSuggestions = 10;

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

  static Future<void> saveLastChat(List<Map<String, String>> chat) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        _lastChat, chat.map((m) => '${m['q']}\u0000${m['a']}').toList());
  }

  static Future<List<Map<String, String>>> loadLastChat() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_lastChat) ?? const []).map((s) {
      final parts = s.split('\u0000');
      return {'q': parts.first, 'a': parts.length > 1 ? parts.last : ''};
    }).toList();
  }
}

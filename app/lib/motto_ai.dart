import 'dart:convert';
import 'dart:io';
import 'motto.dart';

/// Pilihan model gratis aktif di OpenRouter (`:free` atau `openrouter/free`).
const defaultOpenRouterFreeModel = 'openrouter/free';

const presetFreeModels = <(String id, String label)>[
  ('openrouter/free', 'Free Auto Router (Otomatis terbaik)'),
  ('google/gemma-4-26b-a4b-it:free', 'Google Gemma 4 26B A4B (Cepat)'),
  ('google/gemma-4-31b-it:free', 'Google Gemma 4 31B'),
  ('nvidia/nemotron-3.5-lightning:free', 'NVIDIA Nemotron 3.5 Lightning'),
  ('nvidia/nemotron-3.5-super-vl:free', 'NVIDIA Nemotron 3.5 Super VL'),
  ('baidu/ernie-5.5-flash-preview:free', 'Baidu ERNIE 5.5 Flash'),
];

typedef HttpPostFn = Future<({int statusCode, String body})> Function(
  Uri url,
  Map<String, String> headers,
  String body,
);

typedef HttpGetFn = Future<({int statusCode, String body})> Function(
  Uri url,
  Map<String, String> headers,
);

class OpenRouterReply {
  final String text;
  final List<String> sources;
  final String modelUsed;
  final bool usedLocalFallback;
  final String? errorNote;

  const OpenRouterReply({
    required this.text,
    required this.sources,
    required this.modelUsed,
    this.usedLocalFallback = false,
    this.errorNote,
  });
}

/// Klien chat OpenRouter (hanya memakai model `:free` / `openrouter/free`)
/// dengan fallback otomatis ke [Motto] lokal bila offline, rate-limit, atau tanpa key.
class MottoAiClient {
  static const _envKey = String.fromEnvironment('VERA_OPENROUTER_API_KEY');
  final HttpPostFn _post;
  final HttpGetFn _get;

  MottoAiClient({HttpPostFn? post, HttpGetFn? get})
      : _post = post ?? _defaultPost,
        _get = get ?? _defaultGet;

  static String resolveKey(String savedKey) =>
      savedKey.trim().isNotEmpty ? savedKey.trim() : _envKey.trim();

  static bool isFreeModelId(String id) =>
      id == 'openrouter/free' || id.endsWith(':free');

  static Future<({int statusCode, String body})> _defaultPost(
    Uri url,
    Map<String, String> headers,
    String body,
  ) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client.postUrl(url);
      headers.forEach(req.headers.set);
      req.add(utf8.encode(body));
      final res = await req.close().timeout(const Duration(seconds: 25));
      final raw = await res.transform(utf8.decoder).join();
      return (statusCode: res.statusCode, body: raw);
    } finally {
      client.close(force: true);
    }
  }

  static Future<({int statusCode, String body})> _defaultGet(
    Uri url,
    Map<String, String> headers,
  ) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(url);
      headers.forEach(req.headers.set);
      final res = await req.close().timeout(const Duration(seconds: 15));
      final raw = await res.transform(utf8.decoder).join();
      return (statusCode: res.statusCode, body: raw);
    } finally {
      client.close(force: true);
    }
  }

  /// Ambil daftar model yang benar-benar gratis dari endpoint publik OpenRouter.
  Future<List<(String id, String label)>> fetchFreeModels() async {
    final res = await _get(
      Uri.parse('https://openrouter.ai/api/v1/models'),
      const {'User-Agent': 'VERA/1.0', 'Accept': 'application/json'},
    );
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw StateError('OpenRouter models HTTP ${res.statusCode}');
    }
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final list = (decoded['data'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where((m) => isFreeModelId('${m['id'] ?? ''}'))
        .map((m) => ('${m['id']}', '${m['name'] ?? m['id']}'))
        .toList();
    // Pastikan openrouter/free selalu di urutan teratas.
    list.sort((a, b) {
      if (a.$1 == 'openrouter/free') return -1;
      if (b.$1 == 'openrouter/free') return 1;
      return a.$1.compareTo(b.$1);
    });
    return list;
  }

  /// Bangun ringkasan konteks kendaraan + riwayat + pengingat untuk prompt LLM.
  static String buildContext({
    required List<Map<String, dynamic>> vehicles,
    required List<Map<String, dynamic>> history,
    required List<Map<String, dynamic>> reminders,
    int? vehicleId,
  }) {
    final vList = vehicleId == null
        ? vehicles
        : vehicles.where((v) => v['id'] == vehicleId).toList();
    final hList = vehicleId == null
        ? history
        : history.where((h) => h['vehicle_id'] == vehicleId).toList();
    final rList = vehicleId == null
        ? reminders
        : reminders.where((r) {
            final inner = (r['reminder'] as Map<String, dynamic>?) ?? r;
            return inner['vehicle_id'] == vehicleId;
          }).toList();

    final buf = StringBuffer();
    buf.writeln('Today: ${DateTime.now().toIso8601String().substring(0, 10)}');
    buf.writeln('Vehicles:');
    if (vList.isEmpty) {
      buf.writeln('- none');
    } else {
      for (final v in vList) {
        buf.writeln(
          '- id=${v['id']} | ${v['vehicle_type']} | ${v['brand']} ${v['model']} | plate=${v['plate'] ?? '-'} | current_odo=${v['current_odometer']} km',
        );
      }
    }
    buf.writeln('Recent History (up to 40 newest records):');
    if (hList.isEmpty) {
      buf.writeln('- none');
    } else {
      for (final h in hList.take(40)) {
        buf.writeln(
          '- #${h['id']} | date=${h['date']} | kind=${h['kind']} | vehicle_id=${h['vehicle_id']} | amount=${h['amount'] ?? '-'} | odo=${h['odometer'] ?? '-'} | title=${h['title'] ?? '-'}',
        );
      }
    }
    buf.writeln('Active Reminders:');
    final activeRem = rList.where((r) {
      final inner = (r['reminder'] as Map<String, dynamic>?) ?? r;
      return inner['completed_at'] == null;
    }).toList();
    if (activeRem.isEmpty) {
      buf.writeln('- none');
    } else {
      for (final row in activeRem.take(15)) {
        final r = (row['reminder'] as Map<String, dynamic>?) ?? row;
        buf.writeln(
          '- #${r['id']} | vehicle_id=${r['vehicle_id']} | type=${r['kind'] ?? r['type']} | title=${r['title']} | due=${r['due_date'] ?? '-'} | days_left=${row['days_left'] ?? '-'}',
        );
      }
    }
    return buf.toString();
  }

  /// Kirim pertanyaan ke OpenRouter (`:free`). Selalu memastikan model gratis;
  /// mengembalikan [OpenRouterReply] dengan fallback ke `Motto.answer` jika gagal.
  Future<OpenRouterReply> ask({
    required String question,
    required String apiKey,
    required String model,
    required List<Map<String, dynamic>> vehicles,
    required List<Map<String, dynamic>> history,
    required List<Map<String, dynamic>> reminders,
    List<({String text, bool isUser})> chatHistory = const [],
    int? vehicleId,
    String locale = 'id',
  }) async {
    final key = resolveKey(apiKey);
    final safeModel = isFreeModelId(model) ? model : defaultOpenRouterFreeModel;

    if (key.isEmpty) {
      final local = Motto.answer(
        question,
        history,
        vehicleId: vehicleId,
        vehicles: vehicles,
        reminders: reminders,
        locale: locale,
      );
      return OpenRouterReply(
        text: local.text,
        sources: local.sources,
        modelUsed: 'local',
        usedLocalFallback: true,
      );
    }

    final contextText = buildContext(
      vehicles: vehicles,
      history: history,
      reminders: reminders,
      vehicleId: vehicleId,
    );
    final langHint = locale == 'en'
        ? 'Reply naturally in concise English (unless user writes in Indonesian).'
        : 'Jawab dengan ramah dan ringkas dalam bahasa Indonesia (atau ikuti bahasa user).';

    final systemPrompt =
        'You are Motto, the friendly AI vehicle assistant in the VERA app.\n'
        '$langHint\n'
        'Use ONLY the user vehicle data below when answering questions about their spending, refueling intervals, maintenance, odometer, documents, or reminders. '
        'If citing specific records, mention their History ID like #12. '
        'Do not fabricate numbers or records that are not in the data. Format IDR currency cleanly (e.g. Rp50.000).\n\n'
        'USER VEHICLE DATA:\n$contextText';

    final recentTurns = chatHistory.length > 6
        ? chatHistory.sublist(chatHistory.length - 6)
        : chatHistory;

    final messages = <Map<String, String>>[
      {'role': 'system', 'content': systemPrompt},
      for (final m in recentTurns)
        {'role': m.isUser ? 'user' : 'assistant', 'content': m.text},
      {'role': 'user', 'content': question},
    ];

    try {
      final res = await _post(
        Uri.parse('https://openrouter.ai/api/v1/chat/completions'),
        {
          'Authorization': 'Bearer $key',
          'Content-Type': 'application/json',
          'HTTP-Referer': 'https://vera.web.id',
          'X-Title': 'VERA Vehicle Assistant',
        },
        jsonEncode({
          'model': safeModel,
          'messages': messages,
          'temperature': 0.3,
          'max_tokens': 500,
        }),
      );

      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw StateError('HTTP ${res.statusCode}');
      }

      final parsed = jsonDecode(res.body) as Map<String, dynamic>;
      final choices = parsed['choices'] as List?;
      if (choices == null || choices.isEmpty) {
        throw StateError('Empty OpenRouter response');
      }
      final msg = choices.first['message'] as Map?;
      final content = '${msg?['content'] ?? ''}'.trim();
      if (content.isEmpty) throw StateError('Empty message content');

      // Ekstrak nomor #id yang dikutip model untuk panel "Lihat sumber".
      final citedIds = RegExp(r'#(\d+)')
          .allMatches(content)
          .map((m) => int.tryParse(m.group(1)!))
          .whereType<int>()
          .toSet();
      final sources = history
          .where((h) => citedIds.contains((h['id'] as num?)?.toInt()))
          .take(5)
          .map((h) => 'Riwayat #${h['id']} · ${h['date']} · ${h['kind']}')
          .toList();

      return OpenRouterReply(
        text: content,
        sources: sources,
        modelUsed: '${parsed['model'] ?? safeModel}',
      );
    } catch (e) {
      final local = Motto.answer(
        question,
        history,
        vehicleId: vehicleId,
        vehicles: vehicles,
        reminders: reminders,
        locale: locale,
      );
      return OpenRouterReply(
        text: local.text,
        sources: local.sources,
        modelUsed: 'local',
        usedLocalFallback: true,
        errorNote: '$e',
      );
    }
  }
}

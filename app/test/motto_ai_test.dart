import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:vera/motto_ai.dart';

void main() {
  final vehicles = [
    {'id': 1, 'vehicle_type': 'motorcycle', 'brand': 'Honda', 'model': 'Vario 125', 'plate': 'B 1234 VRA', 'current_odometer': 5400},
  ];
  final history = [
    {'id': 10, 'kind': 'fuel', 'date': '2026-11-20', 'vehicle_id': 1, 'amount': 50000.0, 'odometer': 5200.0, 'title': null},
    {'id': 11, 'kind': 'fuel', 'date': '2026-11-27', 'vehicle_id': 1, 'amount': 50000.0, 'odometer': 5400.0, 'title': null},
  ];

  test('hanya izinkan model gratis OpenRouter', () {
    expect(MottoAiClient.isFreeModelId('openrouter/free'), isTrue);
    expect(MottoAiClient.isFreeModelId('google/gemma-4-26b-a4b-it:free'), isTrue);
    expect(MottoAiClient.isFreeModelId('openai/gpt-4o'), isFalse);
  });

  test('tanpa API key otomatis pakai Motto lokal', () async {
    final client = MottoAiClient();
    final res = await client.ask(
      question: 'berapa lama sekali pengisian?',
      apiKey: '',
      model: 'openrouter/free',
      vehicles: vehicles,
      history: history,
      reminders: const [],
    );
    expect(res.usedLocalFallback, isTrue);
    expect(res.text, contains('7.0 hari'));
  });

  test('kirim request OpenRouter hanya memakai model :free & parse sitasi #id', () async {
    late Map<String, dynamic> sentBody;
    late String sentAuth;
    final client = MottoAiClient(
      post: (url, headers, body) async {
        sentAuth = headers['Authorization'] ?? '';
        sentBody = jsonDecode(body) as Map<String, dynamic>;
        return (
          statusCode: 200,
          body: jsonEncode({
            'model': 'google/gemma-4-26b-a4b-it:free',
            'choices': [
              {
                'message': {
                  'content': 'Kamu mengisi BBM tiap 7 hari (terakhir #11 pada 2026-11-27 senilai Rp50.000).'
                }
              }
            ]
          }),
        );
      },
    );

    final res = await client.ask(
      question: 'ceritakan kebiasaan isi bensin saya',
      apiKey: 'sk-or-test-key',
      model: 'openai/gpt-4o', // mencoba model berbayar → harus dipaksa ke openrouter/free
      vehicles: vehicles,
      history: history,
      reminders: const [],
    );

    expect(sentAuth, 'Bearer sk-or-test-key');
    expect(sentBody['model'], 'openrouter/free');
    expect(res.usedLocalFallback, isFalse);
    expect(res.text, contains('7 hari'));
    expect(res.sources, ['Riwayat #11 · 2026-11-27 · fuel']);
  });

  test('HTTP error dari OpenRouter fallback aman ke Motto lokal', () async {
    final client = MottoAiClient(
      post: (_, __, ___) async => (statusCode: 429, body: 'rate limited'),
    );
    final res = await client.ask(
      question: 'berapa pengeluaran BBM?',
      apiKey: 'sk-or-test-key',
      model: 'openrouter/free',
      vehicles: vehicles,
      history: history,
      reminders: const [],
    );
    expect(res.usedLocalFallback, isTrue);
    expect(res.errorNote, contains('429'));
    expect(res.text, contains('100000'));
  });

  test('fetchFreeModels memfilter ketat hanya model gratis', () async {
    final client = MottoAiClient(
      get: (_, __) async => (
        statusCode: 200,
        body: jsonEncode({
          'data': [
            {'id': 'openai/gpt-4o', 'name': 'GPT-4o'},
            {'id': 'google/gemma-4-26b-a4b-it:free', 'name': 'Gemma 4'},
            {'id': 'openrouter/free', 'name': 'Free Router'},
          ]
        }),
      ),
    );
    final models = await client.fetchFreeModels();
    expect(models.map((m) => m.$1), ['openrouter/free', 'google/gemma-4-26b-a4b-it:free']);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vera/assistant_store.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('tambah saran baru', () async {
    final s = await AssistantStore.addSuggestion('berapa BBM?');
    expect(s, ['berapa BBM?']);
  });

  test('saran duplikat tidak dobel', () async {
    await AssistantStore.addSuggestion('berapa BBM?');
    final s = await AssistantStore.addSuggestion('berapa BBM?');
    expect(s.length, 1);
  });

  test('saran terbaru di depan dan dibatasi 10', () async {
    for (var i = 0; i < 12; i++) {
      await AssistantStore.addSuggestion('q$i');
    }
    final s = await AssistantStore.suggestions();
    expect(s.length, 10);
    expect(s.first, 'q11');
  });

  test('draft tersimpan dan bisa dihapus', () async {
    await AssistantStore.saveDraft('draf pertanyaan');
    expect(await AssistantStore.loadDraft(), 'draf pertanyaan');
    await AssistantStore.saveDraft('');
    expect(await AssistantStore.loadDraft(), null);
  });

  test('riwayat chat sesi terakhir tersimpan', () async {
    await AssistantStore.saveLastChat([
      {'q': 'berapa BBM?', 'a': 'total 150000'},
    ]);
    final chat = await AssistantStore.loadLastChat();
    expect(chat.length, 1);
    expect(chat.first['q'], 'berapa BBM?');
  });
}

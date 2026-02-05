import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tidak ada sisa billing/entitlement di kode', () {
    final root = Directory.current.path;
    final main = File('$root/lib/main.dart').readAsStringSync();
    final ffi = File('$root/../core/src/ffi.rs').readAsStringSync();
    final schema = File('$root/../core/src/schema.rs').readAsStringSync();

    assert(!main.contains('Langganan'), 'UI Langganan masih ada');
    assert(!main.contains('loadEntitlement'), 'loadEntitlement masih dipanggil');
    assert(!ffi.contains('entitlement.get'), 'API entitlement.get masih ada');
    assert(!ffi.contains('entitlement.set'), 'API entitlement.set masih ada');
    assert(!schema.contains('CREATE TABLE IF NOT EXISTS entitlements'), 'tabel entitlements masih ada');
    assert(!File('$root/lib/entitlement.dart').existsSync(), 'entitlement.dart masih ada');
    assert(!File('$root/lib/entitlement_store.dart').existsSync(), 'entitlement_store.dart masih ada');
    assert(!File('$root/../core/src/entitlement.rs').existsSync(), 'entitlement.rs masih ada');
    assert(!File('$root/test/entitlement_test.dart').existsSync(), 'entitlement_test.dart masih ada');
    assert(!File('$root/../core/tests/entitlement.rs').existsSync(), 'core/tests/entitlement.rs masih ada');
  });
}

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';

typedef _OpenC = Int64 Function(Pointer<Utf8>);
typedef _OpenD = int Function(Pointer<Utf8>);
typedef _CloseC = Void Function(IntPtr);
typedef _CloseD = void Function(int);
typedef _CallC = Pointer<Utf8> Function(IntPtr, Pointer<Utf8>, Pointer<Utf8>);
typedef _CallD = Pointer<Utf8> Function(int, Pointer<Utf8>, Pointer<Utf8>);
typedef _FreeC = Void Function(Pointer<Utf8>);
typedef _FreeD = void Function(Pointer<Utf8>);

/// Jembatan tipis ke `libvera_core.so` (C ABI dari core/src/capi.rs).
class CoreApi {
  final DynamicLibrary _lib;
  late final _OpenD _open;
  late final _CloseD _close;
  late final _CallD _call;
  late final _FreeD _free;
  late final int _handle;

  CoreApi(String path) : _lib = _load() {
    _open = _lib.lookupFunction<_OpenC, _OpenD>('vera_open');
    _close = _lib.lookupFunction<_CloseC, _CloseD>('vera_close');
    _call = _lib.lookupFunction<_CallC, _CallD>('vera_call');
    _free = _lib.lookupFunction<_FreeC, _FreeD>('vera_free');
    _handle = _open(path.toNativeUtf8());
    if (_handle == 0) throw StateError('Gagal membuka database: $path');
  }

  static DynamicLibrary _load() {
    if (Platform.isLinux || Platform.isAndroid) return DynamicLibrary.open('libvera_core.so');
    if (Platform.isIOS || Platform.isMacOS) return DynamicLibrary.process();
    throw UnsupportedError('Platform ${Platform.operatingSystem} belum didukung');
  }

  /// Panggil method, kembalikan envelope `{ok, data?, error?}`.
  Map<String, dynamic> call(String method, [Map<String, dynamic>? args]) {
    final m = method.toNativeUtf8();
    final a = jsonEncode(args ?? {}).toNativeUtf8();
    final ptr = _call(_handle, m, a);
    final raw = ptr.toDartString();
    _free(ptr);
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  /// Helper: kembalikan `data` atau lempar exception.
  dynamic data(String method, [Map<String, dynamic>? args]) {
    final envelope = call(method, args);
    if (envelope['ok'] != true) throw CoreError(envelope['error'] as String? ?? 'unknown');
    return envelope['data'];
  }

  void dispose() => _close(_handle);
}

class CoreError implements Exception {
  final String message;
  CoreError(this.message);
  @override
  String toString() => 'CoreError: $message';
}

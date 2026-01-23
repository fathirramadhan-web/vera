import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'attachment_rules.dart';
import 'core_api.dart';

/// Daftar lampiran sebuah entri + aksi tambah/buka/hapus.
class AttachmentSheet extends StatefulWidget {
  final CoreApi? api;
  final String kind;
  final int? entryId;
  const AttachmentSheet({super.key, this.api, this.kind = 'fuel', this.entryId});
  @override
  State<AttachmentSheet> createState() => _AttachmentSheetState();
}

class _AttachmentSheetState extends State<AttachmentSheet> {
  List<Map<String, dynamic>> _items = [];
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (widget.api == null || widget.entryId == null) return;
    try {
      final raw = await widget.api!.data('attachment.list', {'kind': widget.kind, 'entry_id': widget.entryId}) as List;
      if (mounted) setState(() => _items = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList());
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _add() async {
    if (widget.api == null || widget.entryId == null) return;
    final picked = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf']);
    final src = picked?.files.single.path;
    if (src == null) return;
    final mime = mimeFor(src);
    if (mime == null) { setState(() => _error = 'Hanya JPG, PNG, atau PDF'); return; }
    final size = await File(src).length();
    if (!attachmentOk(size, mime)) {
      setState(() => _error = 'Ukuran maks ${mime == 'application/pdf' ? '15' : '10'} MB');
      return;
    }
    try {
      final dir = await getApplicationSupportDirectory();
      final dest = '${dir.path}/attachments/${DateTime.now().microsecondsSinceEpoch}-${src.split('/').last}';
      await Directory('${dir.path}/attachments').create(recursive: true);
      await File(src).copy(dest);
      await widget.api!.data('attachment.add', {'kind': widget.kind, 'entry_id': widget.entryId,
        'mime_type': mime, 'path': dest, 'size_bytes': size});
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<void> _remove(Map<String, dynamic> a) async {
    try {
      await widget.api!.data('attachment.remove', {'id': a['id']});
      await _load();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
    child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(20), children: [
      const Text('Lampiran', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 4),
      const Text('Simpan foto struk (maks 10 MB) atau dokumen PDF (maks 15 MB).', style: TextStyle(color: Colors.grey, fontSize: 13)),
      const SizedBox(height: 16),
      if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_error!, style: const TextStyle(color: Colors.red))),
      for (final a in _items) Card(child: ListTile(
        leading: Icon('${a['mime_type']}'.startsWith('image') ? Icons.image_outlined : Icons.picture_as_pdf_outlined),
        title: Text('${a['path']}'.split('/').last, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(sizeLabel((a['size_bytes'] as num).toInt())),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(icon: const Icon(Icons.open_in_new), onPressed: () => OpenFilex.open('${a['path']}')),
          IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _remove(a)),
        ]),
      )),
      OutlinedButton.icon(onPressed: _add, icon: const Icon(Icons.attach_file), label: const Text('Tambah foto/PDF')),
    ]));
}

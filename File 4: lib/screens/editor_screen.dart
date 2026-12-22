import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:super_clipboard/super_clipboard.dart';

import '../utils/quill_pdf_exporter.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final quill.QuillController _controller = quill.QuillController.basic();
  final FocusNode _focusNode = FocusNode();
  String _currentFile = 'untitled.bsedit';
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      if (!_dirty) setState(() => _dirty = true);
    });
  }

  Future<void> _insertImageFromPicker() async {
    final picker = ImagePicker();
    final XFile? file = await picker.pickImage(source: ImageSource.gallery);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    _insertImageBytes(bytes);
  }

  Future<void> _pasteImageFromClipboard() async {
    final clipboard = SystemClipboard.instance;
    if (clipboard == null) {
      _snack('Clipboard not supported on this platform');
      return;
    }
    final reader = await clipboard.read();
    if (!reader.canProvide(Formats.png)) {
      _snack('No image on clipboard. Copy an image first.');
      return;
    }
    final completer = Completer<Uint8List>();
    reader.getFile(Formats.png, (file) async {
      final stream = file.getStream();
      final chunks = <int>[];
      await for (final chunk in stream) {
        chunks.addAll(chunk);
      }
      completer.complete(Uint8List.fromList(chunks));
    });
    final bytes = await completer.future;
    if (bytes.isEmpty) {
      _snack('Failed to read image');
      return;
    }
    _insertImageBytes(bytes);
    _snack('Image pasted');
  }

  void _insertImageBytes(Uint8List bytes) {
    final index = _controller.selection.baseOffset;
    _controller.document.insert(index, quill.Embeddable('image', bytes));
    _controller.updateSelection(
      TextSelection.collapsed(offset: index + 1),
      quill.ChangeSource.local,
    );
  }

  Future<void> _saveDocument() async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$_currentFile');
    final json = jsonEncode(_controller.document.toDelta().toJson());
    await file.writeAsString(json);
    setState(() => _dirty = false);
    _snack('Saved');
  }

  Future<void> _openDocument() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['bsedit', 'txt', 'html'],
    );
    if (result == null || result.files.single.path == null) return;
    final path = result.files.single.path!;
    final content = await File(path).readAsString();
    try {
      final delta = jsonDecode(content);
      _controller.document = quill.Document.fromJson(delta);
    } catch (_) {
      _controller.document = quill.Document()..insert(0, content);
    }
    setState(() => _currentFile = path.split('/').last);
    _snack('Opened $_currentFile');
  }

  Future<void> _exportPdf() async {
    final bytes = await QuillPdfExporter.export(_controller.document);
    await Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: _currentFile.replaceAll('.bsedit', '.pdf'),
    );
  }

  Future<void> _sharePdf() async {
    final bytes = await QuillPdfExporter.export(_controller.document);
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/${_currentFile.replaceAll('.bsedit', '.pdf')}');
    await file.writeAsBytes(bytes);
    await Share.shareXFiles([XFile(file.path)]);
  }

  Future<void> _shareText() async {
    await Share.share(_controller.document.toPlainText());
  }

  void _snack(String msg) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(_dirty ? '$_currentFile •' : _currentFile),
        actions: [
          IconButton(icon: const Icon(Icons.save), onPressed: _saveDocument),
          IconButton(icon: const Icon(Icons.folder_open), onPressed: _openDocument),
          PopupMenuButton<String>(
            onSelected: (v) {
              switch (v) {
                case 'pdf': _exportPdf(); break;
                case 'sharepdf': _sharePdf(); break;
                case 'sharetext': _shareText(); break;
                case 'pasteimg': _pasteImageFromClipboard(); break;
                case 'pickimg': _insertImageFromPicker(); break;
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'pdf', child: Text('Export as PDF')),
              PopupMenuItem(value: 'sharepdf', child: Text('Share as PDF')),
              PopupMenuItem(value: 'sharetext', child: Text('Share as text')),
              PopupMenuDivider(),
              PopupMenuItem(value: 'pickimg', child: Text('Insert image from gallery')),
              PopupMenuItem(value: 'pasteimg', child: Text('Paste image from clipboard')),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          quill.QuillSimpleToolbar(
            controller: _controller,
            configurations: const quill.QuillSimpleToolbarConfigurations(
              multiRowsDisplay: false,
              showFontFamily: false,
              showFontSize: false,
            ),
          ),
          Expanded(
            child: quill.QuillEditor.basic(
              controller: _controller,
              focusNode: _focusNode,
              configurations: const quill.QuillEditorConfigurations(
                padding: EdgeInsets.all(16),
                autoFocus: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
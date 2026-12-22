import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:flutter_quill/flutter_quill.dart' as quill;

class QuillPdfExporter {
  static Future<Uint8List> export(quill.Document doc) async {
    final pdf = pw.Document();
    final ops = doc.toDelta().toJson();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (context) => _buildWidgets(ops),
      ),
    );
    return pdf.save();
  }

  static List<pw.Widget> _buildWidgets(List<dynamic> ops) {
    final widgets = <pw.Widget>[];
    final buffer = StringBuffer();
    pw.TextStyle? currentStyle;
    int? currentHeaderLevel;

    void flush() {
      if (buffer.isEmpty) return;
      final text = buffer.toString();
      buffer.clear();

      if (currentHeaderLevel != null) {
        widgets.add(pw.Padding(
          padding: const pw.EdgeInsets.only(top: 8, bottom: 4),
          child: pw.Text(
            text,
            style: pw.TextStyle(
              fontSize: _headerFontSize(currentHeaderLevel!),
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ));
      } else {
        widgets.add(pw.Paragraph(
          text: text,
          style: currentStyle ?? const pw.TextStyle(fontSize: 12),
        ));
      }
      currentStyle = null;
      currentHeaderLevel = null;
    }

    for (final op in ops) {
      if (op is! Map) continue;
      final insert = op['insert'];
      final attributes = op['attributes'] as Map?;

      if (insert is Map && insert.containsKey('image')) {
        flush();
        final imageData = insert['image'];
        if (imageData is Uint8List) {
          try {
            final image = pw.MemoryImage(imageData);
            widgets.add(pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 8),
              child: pw.Image(image, height: 200, fit: pw.BoxFit.contain),
            ));
          } catch (_) {}
        }
        continue;
      }

      if (insert is! String) continue;

      final isBold = attributes?['bold'] == true;
      final isItalic = attributes?['italic'] == true;
      final isUnderline = attributes?['underline'] == true;
      final header = attributes?['header'];

      if (header != null && header != currentHeaderLevel) {
        flush();
        currentHeaderLevel = header;
      } else if (header == null && currentHeaderLevel != null) {
        flush();
      }

      final newStyle = pw.TextStyle(
        fontSize: header != null ? _headerFontSize(header) : 12,
        fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
        fontStyle: isItalic ? pw.FontStyle.italic : pw.FontStyle.normal,
        decoration: isUnderline ? pw.TextDecoration.underline : null,
      );

      if (currentStyle != null && _styleChanged(currentStyle!, newStyle)) {
        flush();
      }
      currentStyle = newStyle;

      final lines = insert.split('\n');
      for (int i = 0; i < lines.length; i++) {
        buffer.write(lines[i]);
        if (i < lines.length - 1) flush();
      }
    }
    flush();

    if (widgets.isEmpty) widgets.add(pw.Paragraph(text: ''));
    return widgets;
  }

  static double _headerFontSize(int level) {
    switch (level) {
      case 1: return 24;
      case 2: return 20;
      case 3: return 16;
      default: return 14;
    }
  }

  static bool _styleChanged(pw.TextStyle a, pw.TextStyle b) {
    return a.fontWeight != b.fontWeight ||
        a.fontStyle != b.fontStyle ||
        a.decoration != b.decoration ||
        a.fontSize != b.fontSize;
  }
}
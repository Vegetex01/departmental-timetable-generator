import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

/// Browser-only helpers: pick a local file and download a text file.

class PickedFile {
  final String name;
  final Uint8List bytes;
  const PickedFile(this.name, this.bytes);
}

/// Opens the browser's file dialog. Completes with null if nothing is chosen.
Future<PickedFile?> pickSpreadsheet() {
  final completer = Completer<PickedFile?>();
  final input = web.document.createElement('input') as web.HTMLInputElement;
  input.type = 'file';
  input.accept = '.xlsx,.csv,.txt';

  input.onchange = ((web.Event _) {
    final file = input.files?.item(0);
    if (file == null) {
      if (!completer.isCompleted) completer.complete(null);
      return;
    }
    file.arrayBuffer().toDart.then((buf) {
      if (!completer.isCompleted) {
        completer.complete(PickedFile(file.name, buf.toDart.asUint8List()));
      }
    });
  }).toJS;
  input.addEventListener(
    'cancel',
    ((web.Event _) {
      if (!completer.isCompleted) completer.complete(null);
    }).toJS,
  );

  input.click();
  return completer.future;
}

void downloadTextFile(String name, String content) {
  final blob = web.Blob([content.toJS].toJS, web.BlobPropertyBag(type: 'text/csv;charset=utf-8'));
  final url = web.URL.createObjectURL(blob);
  final a = web.document.createElement('a') as web.HTMLAnchorElement;
  a.href = url;
  a.download = name;
  a.click();
  web.URL.revokeObjectURL(url);
}

/// Opens [html] in a new tab. The page prints itself, so the person can
/// choose "Save as PDF" in the browser's print dialog.
void openPrintPreview(String html) {
  final blob = web.Blob([html.toJS].toJS, web.BlobPropertyBag(type: 'text/html'));
  final url = web.URL.createObjectURL(blob);
  web.window.open(url, '_blank');
}

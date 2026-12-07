import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

/// Adegan three.js (web/office3d) di dalam iframe; keadaan simulasi dikirim lewat postMessage.
class Office3d extends StatefulWidget {
  const Office3d({super.key, required this.running, required this.progress, this.result, this.on_ready});

  final bool running;
  final int progress;

  /// Hasil dari backend; kalau ada, ditampilkan di layar dinding dan kamera mendekat.
  final Map<String, dynamic>? result;

  /// Dipanggil saat adegan berhasil digambar (tidak terpanggil kalau 3D tidak didukung).
  final VoidCallback? on_ready;

  @override
  State<Office3d> createState() => _Office3dState();
}

class _Office3dState extends State<Office3d> {
  web.HTMLIFrameElement? frame;
  JSFunction? listener;

  @override
  void initState() {
    super.initState();
    listener = ((web.MessageEvent event) {
      if (event.origin != web.window.location.origin) return;
      final data = event.data.dartify();
      if (data is! Map || data['type'] != 'office-ready') return;
      send();
      widget.on_ready?.call();
    }).toJS;
    web.window.addEventListener('message', listener);
  }

  @override
  void dispose() {
    web.window.removeEventListener('message', listener);
    super.dispose();
  }

  void send() {
    final message = JSObject()
      ..['type'] = 'simulation'.toJS
      ..['running'] = widget.running.toJS
      ..['progress'] = widget.progress.toJS
      ..['result'] = (widget.result == null ? '' : jsonEncode(widget.result)).toJS;
    frame?.contentWindow?.postMessage(message, web.window.location.origin.toJS);
  }

  @override
  void didUpdateWidget(Office3d old) {
    super.didUpdateWidget(old);
    send();
  }

  @override
  Widget build(BuildContext context) {
    // iframe menelan klik: dimatikan selama ada dialog di atas halaman (mis. pemilih tanggal)
    final on_top = ModalRoute.isCurrentOf(context) ?? true;
    frame?.style.pointerEvents = on_top ? 'auto' : 'none';
    return HtmlElementView.fromTagName(
      tagName: 'iframe',
      onElementCreated: (element) {
        final created = element as web.HTMLIFrameElement;
        created.src = 'office3d/index.html';
        created.title = 'Illustration: robot analysts working on your simulation';
        created.style.border = '0';
        created.style.width = '100%';
        created.style.height = '100%';
        created.onload = ((web.Event _) => send()).toJS;
        frame = created;
      },
    );
  }
}

import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import 'search.dart' show search_open;

/// Adegan three.js (web/office3d) di dalam iframe; komunikasi lewat postMessage.
class Office3d extends StatefulWidget {
  const Office3d(
      {super.key,
      required this.running,
      required this.progress,
      this.result,
      this.error,
      this.with_form = false,
      this.draft,
      this.market,
      this.on_ready,
      this.on_failed,
      this.on_draft,
      this.on_run});

  final bool running;
  final int progress;

  /// Hasil dari backend; kalau ada, ditampilkan di layar dinding dan kamera mendekat.
  final Map<String, dynamic>? result;
  final String? error;

  /// Isian portofolio ada di monitor dalam adegan.
  final bool with_form;
  final Map<String, dynamic> Function()? draft;

  /// Harga sebulan per saham untuk monitor dan daftar pilihan (JSON).
  final String? market;

  /// Dipanggil saat adegan berhasil digambar (tidak terpanggil kalau 3D tidak didukung).
  final VoidCallback? on_ready;
  final VoidCallback? on_failed;
  final void Function(String json)? on_draft;
  final VoidCallback? on_run;

  @override
  State<Office3d> createState() => _Office3dState();
}

class _Office3dState extends State<Office3d> {
  web.HTMLIFrameElement? frame;
  JSFunction? listener;
  var ready = false;

  @override
  void initState() {
    super.initState();
    listener = ((web.MessageEvent event) {
      // hanya pesan dari origin sendiri
      if (event.origin != web.window.location.origin) return;
      final data = event.data.dartify();
      if (data is! Map) return;
      switch (data['type']) {
        case 'office-ready':
          ready = true;
          send_desk();
          send_market();
          send();
          widget.on_ready?.call();
        case 'office-failed':
          widget.on_failed?.call();
        case 'office-draft' when widget.with_form && data['data'] is String:
          widget.on_draft?.call(data['data'] as String);
        case 'office-run' when widget.with_form && !widget.running:
          widget.on_run?.call();
      }
    }).toJS;
    web.window.addEventListener('message', listener);
  }

  @override
  void dispose() {
    web.window.removeEventListener('message', listener);
    super.dispose();
  }

  void post(String type, Map<String, JSAny?> fields) {
    final message = JSObject()..['type'] = type.toJS;
    for (final entry in fields.entries) {
      message[entry.key] = entry.value;
    }
    frame?.contentWindow?.postMessage(message, web.window.location.origin.toJS);
  }

  void send() => post('simulation', {
        'running': widget.running.toJS,
        'progress': widget.progress.toJS,
        'result': (widget.result == null ? '' : jsonEncode(widget.result)).toJS,
        'error': (widget.error ?? '').toJS,
        'form': widget.with_form.toJS,
      });

  void send_desk() {
    final draft = widget.draft?.call();
    if (draft != null) post('desk', {'data': jsonEncode(draft).toJS});
  }

  void send_market() {
    final market = widget.market;
    if (market != null) post('market', {'data': market.toJS});
  }

  @override
  void didUpdateWidget(Office3d old) {
    super.didUpdateWidget(old);
    if (!ready) return;
    // isian di layar sempit mungkin sudah diubah sebelum monitor 3D dipakai lagi
    if (widget.with_form && !old.with_form) send_desk();
    if (widget.market != old.market) send_market();
    send();
  }

  @override
  Widget build(BuildContext context) {
    // iframe menelan klik: dimatikan selama ada dialog atau saran pencarian di atas halaman
    final on_top = ModalRoute.isCurrentOf(context) ?? true;
    return ValueListenableBuilder<bool>(
      valueListenable: search_open,
      builder: (context, searching, view) {
        frame?.style.pointerEvents = on_top && !searching ? 'auto' : 'none';
        return view!;
      },
      child: HtmlElementView.fromTagName(
        tagName: 'iframe',
        onElementCreated: (element) {
          final created = element as web.HTMLIFrameElement;
          created.src = 'office3d/index.html';
          created.title = 'Trading floor: build your portfolio and run the simulation';
          created.style.border = '0';
          created.style.width = '100%';
          created.style.height = '100%';
          frame = created;
        },
      ),
    );
  }
}

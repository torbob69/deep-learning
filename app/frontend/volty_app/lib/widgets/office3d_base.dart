import 'dart:convert';

import 'package:material_ui/material_ui.dart';

/// Isi bersama adegan simulator: di web dijalankan dalam iframe, di Android/iOS dalam WebView.
abstract class OfficeScene extends StatefulWidget {
  const OfficeScene(
      {super.key,
      required this.running,
      required this.progress,
      this.inset = 0,
      this.result,
      this.error,
      this.draft,
      this.market,
      this.on_ready,
      this.on_failed,
      this.on_draft,
      this.on_run});

  final bool running;
  final int progress;

  /// Piksel di tepi bawah adegan yang tertutup bar navigasi.
  final double inset;

  /// Hasil dari backend; kalau ada, ditampilkan di monitor utama (monitor yang sama dengan isian).
  final Map<String, dynamic>? result;
  final String? error;

  /// Isian awal untuk monitor.
  final Map<String, dynamic> Function()? draft;

  /// Harga sebulan per saham untuk monitor dan daftar pilihan (JSON).
  final String? market;

  /// Dipanggil saat adegan berhasil digambar (tidak terpanggil kalau tidak didukung).
  final VoidCallback? on_ready;
  final VoidCallback? on_failed;
  final void Function(String json)? on_draft;
  final VoidCallback? on_run;
}

mixin OfficeBridge<T extends OfficeScene> on State<T> {
  var ready = false;

  /// Kirim satu pesan ke adegan.
  void post(Map<String, Object> message);

  /// Pesan dari adegan; isinya tidak dipercaya.
  void handle(Object? data) {
    if (!mounted || data is! Map) return;
    switch (data['type']) {
      case 'office-ready':
        ready = true;
        send_desk();
        send_market();
        send();
        widget.on_ready?.call();
      case 'office-failed':
        widget.on_failed?.call();
      case 'office-draft' when data['data'] is String:
        widget.on_draft?.call(data['data'] as String);
      case 'office-run' when !widget.running:
        widget.on_run?.call();
    }
  }

  void send() => post({
        'type': 'simulation',
        'running': widget.running,
        'progress': widget.progress,
        'result': widget.result == null ? '' : jsonEncode(widget.result),
        'error': widget.error ?? '',
        'form': true,
        'inset': widget.inset,
      });

  void send_desk() {
    final draft = widget.draft?.call();
    if (draft != null) post({'type': 'desk', 'data': jsonEncode(draft)});
  }

  void send_market() {
    final market = widget.market;
    if (market != null) post({'type': 'market', 'data': market});
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!ready) return;
    if (widget.market != oldWidget.market) send_market();
    send();
  }
}

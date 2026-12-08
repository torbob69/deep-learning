import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../theme.dart';
import 'office3d_base.dart';

final scene_supported = Platform.isAndroid || Platform.isIOS;
// iOS memakai monitor datar tanpa 3D (permintaan pemilik proyek)
final scene_animated = Platform.isAndroid;

const _types = {
  'html': 'text/html; charset=utf-8',
  'js': 'text/javascript; charset=utf-8',
  'png': 'image/png',
  'ttf': 'font/ttf',
};

/// Alamat URL ke nama aset; null = tidak boleh disajikan. Susunannya sama dengan build web.
String? asset_for(String path) {
  if (path.contains('..')) return null;
  if (path.startsWith('/office3d/')) return 'web$path';
  if (path.startsWith('/assets/assets/')) return path.substring('/assets/'.length);
  return null;
}

/// Adegan yang sama dengan web, di dalam WebView. File disajikan dari aset aplikasi lewat server
/// di 127.0.0.1, supaya alamat relatif, font, dan tekstur WebGL bekerja seperti di browser.
class Office3d extends OfficeScene {
  const Office3d(
      {super.key,
      required super.running,
      required super.progress,
      super.inset,
      super.result,
      super.error,
      super.draft,
      super.market,
      super.on_ready,
      super.on_failed,
      super.on_draft,
      super.on_run});

  @override
  State<Office3d> createState() => _Office3dState();
}

class _Office3dState extends State<Office3d> with OfficeBridge<Office3d> {
  HttpServer? server;
  WebViewController? controller;

  @override
  void initState() {
    super.initState();
    start();
  }

  Future<void> start() async {
    try {
      final bound = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      if (!mounted) {
        await bound.close(force: true);
        return;
      }
      server = bound..listen(serve);
      final origin = 'http://127.0.0.1:${bound.port}/';
      final created = WebViewController();
      await created.setJavaScriptMode(JavaScriptMode.unrestricted);
      await created.setBackgroundColor(background);
      await created.addJavaScriptChannel('Volty', onMessageReceived: (message) {
        try {
          handle(jsonDecode(message.message));
        } on FormatException {
          // pesan rusak diabaikan
        }
      });
      // WebView ini hanya untuk adegan sendiri
      await created.setNavigationDelegate(NavigationDelegate(
          onNavigationRequest: (request) =>
              request.url.startsWith(origin) ? NavigationDecision.navigate : NavigationDecision.prevent));
      await created.loadRequest(Uri.parse('${origin}office3d/index.html${scene_animated ? '' : '?flat=1'}'));
      if (mounted) setState(() => controller = created);
    } catch (_) {
      if (mounted) widget.on_failed?.call();
    }
  }

  Future<void> serve(HttpRequest request) async {
    final response = request.response;
    final name = asset_for(Uri.decodeComponent(request.uri.path));
    try {
      if (request.method != 'GET' || name == null) throw const FormatException();
      final data = await rootBundle.load(name);
      response.headers.set(HttpHeaders.contentTypeHeader, _types[name.split('.').last] ?? 'application/octet-stream');
      response.add(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    } catch (_) {
      response.statusCode = HttpStatus.notFound;
    }
    await response.close();
  }

  @override
  void post(Map<String, Object> message) =>
      controller?.runJavaScript('window.office_receive && window.office_receive(${jsonEncode(message)})');

  @override
  void dispose() {
    server?.close(force: true);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final view = controller;
    if (view == null) return const ColoredBox(color: background);
    return WebViewWidget(
      controller: view,
      // geseran di dalam adegan tidak boleh diambil gulir halaman
      gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new)},
    );
  }
}

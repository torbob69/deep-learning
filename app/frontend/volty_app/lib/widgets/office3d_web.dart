import 'dart:js_interop';

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import 'office3d_base.dart';
import 'search.dart' show search_open;

const scene_supported = true;
const scene_animated = true;

/// Adegan three.js (web/office3d) di dalam iframe; komunikasi lewat postMessage.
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
  web.HTMLIFrameElement? frame;
  JSFunction? listener;

  @override
  void initState() {
    super.initState();
    listener = ((web.MessageEvent event) {
      // hanya pesan dari origin sendiri
      if (event.origin == web.window.location.origin) handle(event.data.dartify());
    }).toJS;
    web.window.addEventListener('message', listener);
  }

  @override
  void dispose() {
    web.window.removeEventListener('message', listener);
    super.dispose();
  }

  @override
  void post(Map<String, Object> message) =>
      frame?.contentWindow?.postMessage(message.jsify(), web.window.location.origin.toJS);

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

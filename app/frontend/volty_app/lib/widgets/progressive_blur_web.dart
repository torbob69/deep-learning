import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

// radius blur tiap lapisan; masing-masing dipudarkan dengan mask supaya sambungannya tidak terlihat
const _radii = [0.5, 1.0, 2.0, 4.0, 8.0, 16.0];

class ProgressiveBlur extends StatelessWidget {
  const ProgressiveBlur({super.key});

  static void _build(Object element) {
    final host = element as web.HTMLElement;
    host.style
      ..position = 'relative'
      ..width = '100%'
      ..height = '100%'
      ..pointerEvents = 'none';
    final step = 100 / (_radii.length + 2);
    for (final (index, radius) in _radii.indexed) {
      final layer = web.document.createElement('div') as web.HTMLElement;
      final start = step * index;
      // dua lapisan terkuat bertahan sampai tepi bawah
      final tail = index >= _radii.length - 2
          ? 'black 100%'
          : 'black ${start + step * 2}%, transparent ${start + step * 3}%';
      final mask = 'linear-gradient(to bottom, transparent $start%, black ${start + step}%, $tail)';
      layer.style
        ..position = 'absolute'
        ..top = '0'
        ..left = '0'
        ..right = '0'
        ..bottom = '0'
        ..pointerEvents = 'none';
      layer.style.setProperty('backdrop-filter', 'blur(${radius}px)');
      layer.style.setProperty('-webkit-backdrop-filter', 'blur(${radius}px)');
      layer.style.setProperty('mask-image', mask);
      layer.style.setProperty('-webkit-mask-image', mask);
      host.appendChild(layer);
    }
  }

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
      tagName: 'div', hitTestBehavior: PlatformViewHitTestBehavior.transparent, onElementCreated: _build);
}

/// Kaca untuk lapisan yang muncul di atas halaman (laci, menu, popup). Memakai CSS karena
/// BackdropFilter Flutter web tidak melihat apa pun di bawah elemen HTML (bar bawah, adegan 3D).
///
/// `fade` memudarkan kaca lewat `opacity` milik elemen blur sendiri. Opacity Flutter di atasnya dipasang pada
/// pembungkus elemen itu, dan pembungkus yang tembus pandang membuat `backdrop-filter` tidak melihat halaman.
class GlassBlur extends StatefulWidget {
  const GlassBlur({super.key, required this.corners, required this.child, this.sigma = 18, this.fade});

  final BorderRadius corners;
  final double sigma;
  final Widget child;
  final Animation<double>? fade;

  @override
  State<GlassBlur> createState() => _GlassBlurState();
}

class _GlassBlurState extends State<GlassBlur> {
  web.HTMLElement? host;

  @override
  void initState() {
    super.initState();
    widget.fade?.addListener(apply_fade);
  }

  @override
  void didUpdateWidget(GlassBlur old_widget) {
    super.didUpdateWidget(old_widget);
    if (old_widget.fade != widget.fade) {
      old_widget.fade?.removeListener(apply_fade);
      widget.fade?.addListener(apply_fade);
      apply_fade();
    }
  }

  @override
  void dispose() {
    widget.fade?.removeListener(apply_fade);
    super.dispose();
  }

  void apply_fade() {
    host?.style.opacity = '${widget.fade?.value ?? 1}';
  }

  void create(Object element) {
    final corners = widget.corners;
    host = element as web.HTMLElement;
    host!.style
      ..width = '100%'
      ..height = '100%'
      ..pointerEvents = 'none'
      ..borderRadius = '${corners.topLeft.x}px ${corners.topRight.x}px '
          '${corners.bottomRight.x}px ${corners.bottomLeft.x}px';
    host!.style.setProperty('backdrop-filter', 'blur(${widget.sigma}px)');
    host!.style.setProperty('-webkit-backdrop-filter', 'blur(${widget.sigma}px)');
    apply_fade();
  }

  @override
  Widget build(BuildContext context) {
    final fade = widget.fade;
    return Stack(children: [
      Positioned.fill(
        child: IgnorePointer(
          child: HtmlElementView.fromTagName(
              tagName: 'div', hitTestBehavior: PlatformViewHitTestBehavior.transparent, onElementCreated: create),
        ),
      ),
      if (fade == null) widget.child else FadeTransition(opacity: fade, child: widget.child),
    ]);
  }
}

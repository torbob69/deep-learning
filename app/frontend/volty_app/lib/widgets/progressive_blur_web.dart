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

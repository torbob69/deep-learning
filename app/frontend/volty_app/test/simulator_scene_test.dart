import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:volty_app/features/simulator.dart';

String scene_file(String name) => File('web/office3d/$name').readAsStringSync();

void main() {
  test('ringkasan hasil untuk pembaca layar memuat angka utama', () {
    final text = result_summary({
      'metrics': {
        'start_value': 10000,
        'median_final': 10210,
        'prob_loss': 0.41,
        'var_95': 0.13,
        'cvar_95': 0.17,
        'median_max_drawdown': 0.06,
      },
    });
    expect(text, contains('Median \$10,210 from \$10,000'));
    expect(text, contains('Chance of loss 41.0%'));
    expect(text, contains('max drawdown 6.0%'));
  });

  test('isian, progres, dan hasil ada di satu layar utama (#desk)', () {
    final html = scene_file('index.html');
    final desk = html.substring(html.indexOf('<section id="desk"'), html.indexOf('</section>'));
    for (final id in ['order', 'output', 'board', 'edit', 'again', 'run']) {
      expect(desk, contains('id="$id"'), reason: '#$id harus ada di dalam monitor utama');
    }
    expect(html.indexOf('src="monitor.js"'), greaterThan(html.indexOf('src="result.js"')));
    expect(html.indexOf('src="monitor.js"'), lessThan(html.indexOf("'flat.js'")));
  });

  test('tidak ada layar dinding, panel Flutter, atau kamera hasil terpisah', () {
    final office = scene_file('office.js');
    expect(office, isNot(contains("view === 'wall'")));
    expect(office, isNot(contains('replay.draw')));
    expect(office, isNot(contains('fade_wall')));
    expect(scene_file('flat.js'), isNot(contains('result_screen.draw')));
    expect(scene_file('flat.js'), isNot(contains("'wall'")));
  });

  test('monitor utama hanya mengirim satu jenis pesan ke aplikasi: office-run', () {
    final sent = RegExp(r"send\(\{ type: '([a-z-]+)'").allMatches(scene_file('monitor.js'));
    expect({for (final match in sent) match.group(1)}, {'office-run'});
  });
}

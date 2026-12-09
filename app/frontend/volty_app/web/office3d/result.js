// Layar dinding setelah simulasi selesai: rentang skenario diputar hari demi hari, lalu bisa digeser.
// Backend hanya memberi persentil per hari; metrik lain milik akhir periode, jadi baru muncul di akhir.
(function () {
  'use strict';

  const replay_seconds = 3.4;
  const reveal_seconds = 1.1;
  // posisi dalam piksel kanvas: lebar 1350 x 1000, tegak (HP) 800 x 1300
  const layouts = {
    wide: { chart: { left: 222, right: 1290, top: 270, bottom: 655 }, margin: 50, from: [0, 128], actual: 224,
      rule: 728, metrics: [50, 300, 782, 112], risk: [690, 782, 832, 36, 320] },
    tall: { chart: { left: 40, right: 760, top: 340, bottom: 690 }, margin: 40, from: [0, 224], actual: 276,
      rule: 770, metrics: [40, 380, 830, 112], risk: [40, 1066, 1110, 40, 380] },
  };
  let chart = layouts.wide.chart;

  let result = null;
  let elapsed = 0;
  let hover = null;
  const logos = {};

  const clamp = (value) => Math.max(0, Math.min(1, value));
  const ease_out = (value) => 1 - Math.pow(1 - value, 4);
  const money = (value) => '$' + Math.round(value).toLocaleString('en-US');
  const share = (value) => (value * 100).toFixed(1) + '%';
  const signed = (value) => (value >= 0 ? '+' : '−') + Math.abs(value * 100).toFixed(1) + '%';
  const days = () => result.fan.p50.length - 1;
  // nilai di antara dua hari, supaya garis tumbuh mulus
  const at = (values, day) => {
    const i = Math.min(Math.floor(day), values.length - 1);
    const next = Math.min(i + 1, values.length - 1);
    return values[i] + (values[next] - values[i]) * (day - i);
  };
  const replay_day = () => (0.5 - Math.cos(Math.PI * clamp(elapsed / replay_seconds)) / 2) * days();
  const shown_day = () => (hover === null ? replay_day() : hover);

  function logo(ticker) {
    if (!logos[ticker]) {
      logos[ticker] = new Image();
      logos[ticker].src = '../assets/assets/logos/' + encodeURIComponent(ticker) + '.png';
    }
    return logos[ticker];
  }

  /** live (0..1) memudarkan denyut dan kilau saat layar tidak sedang dibaca. */
  function draw(context, width, height, time, still, live = 1) {
    const tall = width < height;
    const layout = tall ? layouts.tall : layouts.wide;
    chart = layout.chart;
    const edge = layout.margin;
    const metrics = result.metrics;
    const fan = result.fan;
    const actual = result.actual ? result.actual.values : null;
    const start = metrics.start_value;
    const day = shown_day();
    const settled = hover === null ? clamp((elapsed - replay_seconds) / 0.35) : 0;
    const done = hover === null && elapsed >= replay_seconds;
    const reveal = clamp((elapsed - replay_seconds) / reveal_seconds);
    const tone = (value) => (Math.round(value) === Math.round(start) ? '#EFEFF1' : value > start ? '#55C4A2' : '#E7556E');
    const text = (value, x, y, size, color, weight, align) => {
      context.fillStyle = color || '#ADADB8';
      // layar HP mengecilkan kanvas lebih jauh, jadi huruf kecilnya dinaikkan
      context.font = (weight || 400) + ' ' + (tall && size < 32 ? size * 1.12 : size) + 'px Inter, system-ui, sans-serif';
      context.textAlign = align || 'left';
      context.fillText(value, x, y);
      context.textAlign = 'left';
      return context.measureText(value).width;
    };

    context.globalAlpha = 1 - settled;
    text('Day ' + Math.round(day) + ' of ' + days(), edge, 62, tall ? 30 : 34, '#9D7BEA', 500);
    context.globalAlpha = settled;
    text('Median after ' + days() + ' trading days · 5,000 scenarios', edge, 62, tall ? 30 : 34, '#ADADB8', 500);
    context.globalAlpha = 1;
    const median = at(fan.p50, day);
    const wide = text(money(median), edge, 170, 112, tone(median), 400);
    if (tall) {
      const change = text(signed(median / start - 1), edge, 224, 42, tone(median), 500);
      text('from ' + money(start) + ' invested', edge + change + 20, 224, 28);
    } else {
      text(signed(median / start - 1), edge + wide + 34, 128, 46, tone(median), 500);
      text('from ' + money(start) + ' invested', edge + wide + 34, 170, 30);
    }
    if (actual) {
      const real = at(actual, Math.min(day, actual.length - 1));
      const taken = text('Actual ' + money(real), edge, layout.actual, tall ? 28 : 32, tone(real), 500);
      context.globalAlpha = settled;
      text(', percentile ' + Math.round(result.actual.percentile) + ' of all scenarios',
        edge + taken, layout.actual, tall ? 28 : 32, tone(real), 500);
      context.globalAlpha = 1;
    }

    // skala dipatok dari seluruh periode, supaya pertumbuhan rentang terasa
    const all = fan.p5.concat(fan.p95, actual || [], [start]);
    const low = Math.min.apply(null, all);
    const high = Math.max.apply(null, all);
    const x = (d) => chart.left + (d / days()) * (chart.right - chart.left);
    const y = (value) => chart.bottom - ((value - low) / (high - low || 1)) * (chart.bottom - chart.top);

    context.lineWidth = 2;
    context.strokeStyle = '#26232f';
    [low, high].forEach((value) => {
      context.beginPath(); context.moveTo(chart.left, y(value)); context.lineTo(chart.right, y(value)); context.stroke();
      text(money(value), edge, y(value) + (tall ? -8 : 9), 26);
    });
    context.setLineDash([6, 10]);
    context.strokeStyle = '#6b6878';
    context.beginPath(); context.moveTo(chart.left, y(start)); context.lineTo(chart.right, y(start)); context.stroke();
    context.setLineDash([]);
    if (!tall) text('Start ' + money(start), edge, y(start) + 9, 24, '#EFEFF1', 500);

    const points = [];
    for (let d = 0; d < day; d++) points.push(d);
    points.push(day);
    const trace = (values, from_end) => {
      const order = from_end ? points.slice().reverse() : points;
      order.forEach((d, i) => context[i === 0 && !from_end ? 'moveTo' : 'lineTo'](x(d), y(at(values, d))));
    };
    [['p5', 'p95', 'rgba(157, 123, 234, 0.2)'], ['p25', 'p75', 'rgba(157, 123, 234, 0.4)']].forEach((band) => {
      context.beginPath();
      trace(fan[band[1]]);
      trace(fan[band[0]], true);
      context.closePath();
      context.fillStyle = band[2];
      context.fill();
    });
    const stroke = (values, color, width_of_line, dash) => {
      context.beginPath();
      context.setLineDash(dash || []);
      trace(values);
      context.strokeStyle = color;
      context.lineWidth = width_of_line;
      context.stroke();
      context.setLineDash([]);
    };
    stroke(fan.p50, '#EFEFF1', 5);
    if (actual) stroke(actual.slice(0, days() + 1), '#55C4A2', 5, [18, 12]);

    // kilau berjalan di garis median, hanya setelah putaran selesai
    const shine_alpha = live * clamp((elapsed - replay_seconds) / reveal_seconds);
    if (done && !still && shine_alpha > 0) {
      context.globalAlpha = shine_alpha;
      const phase = ((time % 4) / 4) * 1.6 - 0.3;
      const centre = chart.left + phase * (chart.right - chart.left);
      const shine = context.createLinearGradient(centre - 130, 0, centre + 130, 0);
      shine.addColorStop(0, 'rgba(157, 123, 234, 0)');
      shine.addColorStop(0.5, 'rgba(157, 123, 234, 1)');
      shine.addColorStop(1, 'rgba(157, 123, 234, 0)');
      stroke(fan.p50, shine, 9);
      context.globalAlpha = 1;
    }

    const head = x(day);
    context.strokeStyle = 'rgba(239, 239, 241, 0.35)';
    context.lineWidth = 2;
    context.beginPath(); context.moveTo(head, chart.top - 10); context.lineTo(head, chart.bottom + 12); context.stroke();
    const dot = (value, color, radius) => {
      context.fillStyle = color;
      context.beginPath(); context.arc(head, y(value), radius, 0, Math.PI * 2); context.fill();
    };
    if (!still) {
      const pulse = (time % 1.6) / 1.6;
      context.strokeStyle = 'rgba(239, 239, 241, ' + (0.7 * (1 - pulse) * live) + ')';
      context.lineWidth = 3;
      context.beginPath(); context.arc(head, y(median), 9 + pulse * 18, 0, Math.PI * 2); context.stroke();
    }
    dot(median, '#EFEFF1', 9);
    dot(at(fan.p95, day), '#9D7BEA', 6);
    dot(at(fan.p5, day), '#9D7BEA', 6);

    // nilai tepi rentang menempel di kepala grafik
    // saat diputar label menggeser ke sisi kiri kepala grafik, bukan meloncat; saat dibaca langsung pindah
    const near = clamp((head - (chart.right - 340)) / 80);
    const flipped = hover === null ? near * near * (3 - 2 * near) : Number(head > chart.right - 300);
    const label = (title, value, offset) => {
      context.font = '500 28px Inter, system-ui, sans-serif';
      const px = head + 18 - flipped * (context.measureText(title + ' ' + money(value)).width + 36);
      const py = Math.max(chart.top - 4, Math.min(chart.bottom + 6, y(value) + offset));
      context.lineWidth = 7;
      context.strokeStyle = 'rgba(19, 17, 25, 0.9)';
      context.strokeText(title + ' ' + money(value), px, py);
      text(title + ' ' + money(value), px, py, 28, '#EFEFF1', 500);
    };
    // label memudar masuk begitu rentangnya cukup lebar
    const room = clamp((y(at(fan.p5, day)) - y(at(fan.p95, day)) - 44) / 24);
    if (room > 0) {
      context.globalAlpha = room;
      label('Best 5%', at(fan.p95, day), -6);
      label('Worst 5%', at(fan.p5, day), 24);
      context.globalAlpha = 1;
    }
    text(tall ? 'Start ' + money(start) : 'Start', chart.left, chart.bottom + 44, 24);
    text('Day ' + days(), chart.right, chart.bottom + 44, 24, '#ADADB8', 400, 'right');
    text(tall ? (actual ? 'dashed: actual' : 'slide to read a day')
      : 'Shaded: 50% and 90% ranges · ' + (actual ? 'dashed: actual' : 'move across to read a day'),
      (chart.left + chart.right) / 2, chart.bottom + 44, 24, '#ADADB8', 400, 'center');

    context.strokeStyle = '#2F2F35';
    context.lineWidth = 2;
    context.beginPath(); context.moveTo(edge, layout.rule); context.lineTo(width - edge, layout.rule); context.stroke();

    [['Chance of loss', metrics.prob_loss], ['VaR 95%', metrics.var_95], ['CVaR 95%', metrics.cvar_95],
      ['Max drawdown', metrics.median_max_drawdown]].forEach((item, index) => {
      const [left, next, top, gap] = layout.metrics;
      const px = left + (index % 2) * (next - left + (tall ? 0 : 50));
      const py = top + Math.floor(index / 2) * gap;
      const part = ease_out(clamp(reveal * 1.6 - index * 0.2));
      // angka-angka ini milik akhir periode: diredupkan saat membaca hari lain
      context.globalAlpha = hover === null || hover === days() ? 1 : 0.4;
      text(item[0], px, py, 28);
      text(part === 0 ? '–' : share(item[1] * part), px, py + 64, 60, '#EFEFF1', 400);
      context.globalAlpha = 1;
    });
    if (hover !== null && hover !== days()) text('Metrics are for day ' + days(), edge, tall ? 1012 : 990, 22);

    const shares = metrics.risk_contribution || [];
    const tickers = result.tickers || [];
    const [risk_x, risk_y, row_y, row_gap, column] = layout.risk;
    text('Risk contribution', risk_x, risk_y, 30, '#EFEFF1', 500);
    text('share of the worst 5% loss', width - edge, risk_y, 24, '#ADADB8', 400, 'right');
    if (shares.every((value) => value === 0)) {
      text('No risk contribution.', risk_x, row_y + 8, 28);
      return;
    }
    shares.slice(0, 10).forEach((value, index) => {
      const part = ease_out(clamp(reveal * 1.8 - index * 0.08));
      if (part === 0) return;
      const two = shares.length > 5;
      const px = risk_x + (two && index >= 5 ? column : 0);
      const py = row_y + (two ? index % 5 : index) * row_gap;
      const shift = (1 - part) * 26;
      const image = logo(String(tickers[index] || ''));
      context.globalAlpha = part;
      if (image.complete && image.naturalWidth) {
        context.save();
        context.beginPath(); context.arc(px + 14 + shift, py - 10, 14, 0, Math.PI * 2); context.clip();
        context.drawImage(image, px + shift, py - 24, 28, 28);
        context.restore();
      }
      text(String(tickers[index] || ''), px + 40 + shift, py, 28, '#EFEFF1', 500);
      if (value < 0) text('hedge', px + 140 + shift, py, 24, '#55C4A2');
      text(Math.round(value * 100 * part) + '%', two ? px + column - 40 : width - edge, py, 28, '#EFEFF1', 500, 'right');
      context.globalAlpha = 1;
    });
    if (shares.some((value) => value < 0)) {
      text('Hedge: rises when the portfolio falls.', width - edge, height - 10, 22, '#ADADB8', 400, 'right');
    }
  }

  window.result_screen = {
    draw: draw,
    load(next) {
      result = next;
      elapsed = 0;
      hover = null;
    },
    /** Maju sebesar step detik; true selama masih ada yang berubah. */
    advance(step) {
      const before = elapsed;
      elapsed += step;
      return before < replay_seconds + reveal_seconds;
    },
    finish() {
      elapsed = Math.max(elapsed, replay_seconds + reveal_seconds);
      hover = null;
    },
    replay() {
      elapsed = 0;
      hover = null;
    },
    /** Titik kursor dalam piksel kanvas; null = kursor pergi. Mengembalikan true bila tampilan berubah. */
    point(px, py) {
      const inside = px !== null && py > chart.top - 50 && py < chart.bottom + 60 && elapsed >= replay_seconds;
      const next = inside ? Math.round(clamp((px - chart.left) / (chart.right - chart.left)) * days()) : null;
      if (next === hover) return false;
      hover = next;
      return true;
    },
    step(direction) {
      if (elapsed < replay_seconds) return;
      hover = Math.max(0, Math.min(days(), (hover === null ? days() : hover) + direction));
    },
  };
})();

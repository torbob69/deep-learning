// Layar utama di meja pengguna: isian, progres, dan hasil bergantian di monitor yang sama.
// Isian ada di desk.js, hasil digambar result.js; file ini memilih mana yang tampil dan menggambar progres.
(function () {
  'use strict';

  const root = document.getElementById('desk');
  const order = document.getElementById('order');
  const output = document.getElementById('output');
  const actions = document.getElementById('actions');
  const board = document.getElementById('board');
  const summary = document.getElementById('summary');
  const last_result = document.getElementById('last_result');
  const heading = root.querySelector('h1');
  const context = board.getContext('2d');
  const screen = window.result_screen;

  let mode = '';
  let running = false;
  let result = null;
  let editing = false;
  let last_error = '';
  let dirty = true;

  const is_list = (value) => Array.isArray(value) && value.length > 1 && value.every(Number.isFinite);
  function usable(value) {
    if (!value || !value.metrics || !value.fan) return false;
    const metric_keys = ['median_final', 'start_value', 'prob_loss', 'var_95', 'cvar_95', 'median_max_drawdown'];
    const fan = value.fan;
    if (!metric_keys.every((key) => Number.isFinite(value.metrics[key])) || !is_list(fan.p50)) return false;
    const same_length = (key) => is_list(fan[key]) && fan[key].length === fan.p50.length;
    if (!['p5', 'p25', 'p75', 'p95'].every(same_length)) return false;
    if (value.actual && !is_list(value.actual.values)) return false;
    return !value.metrics.risk_contribution || Array.isArray(value.metrics.risk_contribution);
  }

  const money = (value) => '$' + Math.round(value).toLocaleString('en-US');
  const share = (value) => (value * 100).toFixed(1) + '%';

  function summary_of(data) {
    const metrics = data.metrics;
    return 'Simulation result. Median ' + money(metrics.median_final) + ' from ' + money(metrics.start_value)
      + '. Chance of loss ' + share(metrics.prob_loss) + ', VaR 95% ' + share(metrics.var_95) + ', CVaR 95% '
      + share(metrics.cvar_95) + ', max drawdown ' + share(metrics.median_max_drawdown) + '.';
  }

  function changed() {
    dirty = true;
    window.dispatchEvent(new CustomEvent('monitor-changed'));
  }

  function resize() {
    const tall = window.innerWidth < 600;
    const width = tall ? 800 : 1350;
    if (board.width === width) return;
    board.width = width;
    board.height = tall ? 1300 : 1000;
    dirty = true;
  }

  function refresh() {
    const next = running ? 'running' : result && !editing ? 'result' : 'form';
    last_result.hidden = !(result && next === 'form');
    if (next === mode) return;
    const first = mode === '';
    const keep_focus = !first && document.hasFocus() && (root.contains(document.activeElement) || document.activeElement === document.body);
    mode = next;
    order.hidden = next !== 'form';
    output.hidden = next === 'form';
    output.dataset.mode = next;
    actions.hidden = next !== 'result';
    summary.textContent = next === 'result' ? summary_of(result) : next === 'running' ? 'Running 5,000 scenarios.' : '';
    output.setAttribute('aria-label', next === 'running' ? 'Running 5,000 scenarios' : 'Simulation result');
    board.setAttribute('aria-label', 'Chart of the simulated portfolio value. Left and right arrows read each day.');
    if (!first && next !== 'form') {
      output.classList.remove('enter');
      void output.offsetWidth;
      output.classList.add('enter');
    }
    if (keep_focus) (next === 'result' ? board : next === 'running' ? output : heading).focus({ preventScroll: true });
    changed();
  }

  function progress_screen(width, height, count, noise) {
    const text = (value, size, color, weight, y) => {
      context.fillStyle = color;
      context.font = weight + ' ' + size + 'px Inter, system-ui, sans-serif';
      context.fillText(value, 56, y);
    };
    text('Running simulation', 66, '#EFEFF1', 500, 110);
    text(Math.round(count * 5000).toLocaleString('en-US') + ' of 5,000 scenarios', 46, '#ADADB8', 400, 180);

    const origin = height * 0.66;
    const paths = 26;
    const reach = Math.max(count, 0.04);
    for (let p = 0; p < paths; p++) {
      const drift = (p / (paths - 1) - 0.5) * 2;
      context.beginPath();
      context.moveTo(56, origin);
      for (let n = 1; n <= Math.ceil(40 * reach); n++) {
        // titik terakhir pecahan, supaya garis tumbuh tanpa meloncat per ruas
        const i = Math.min(n, 40 * reach);
        const spread = Math.sqrt(i / 40) * drift * height * 0.27;
        context.lineTo(56 + (i / 40) * (width - 112), origin + spread + Math.sin(i * 0.9 + p * 7 + noise) * 10);
      }
      context.strokeStyle = Math.abs(drift) < 0.12 ? '#EFEFF1' : 'rgba(157, 123, 234, 0.38)';
      context.lineWidth = Math.abs(drift) < 0.12 ? 6 : 3;
      context.stroke();
    }
  }

  function scrub(event) {
    if (mode !== 'result') return;
    const bounds = board.getBoundingClientRect();
    // kanvas dipasang dengan object-fit: contain
    const scale = Math.min(bounds.width / board.width, bounds.height / board.height);
    const x = (event.clientX - bounds.left - (bounds.width - board.width * scale) / 2) / scale;
    const y = (event.clientY - bounds.top - (bounds.height - board.height * scale) / 2) / scale;
    if (screen.point(x, y)) changed();
  }

  function release() {
    if (screen.point(null)) changed();
  }

  board.addEventListener('pointerdown', scrub);
  board.addEventListener('pointermove', scrub);
  board.addEventListener('pointerleave', release);
  board.addEventListener('pointercancel', release);
  board.addEventListener('keydown', (event) => {
    if (mode !== 'result') return;
    const direction = { ArrowLeft: -1, ArrowRight: 1 }[event.key];
    if (direction) screen.step(direction);
    else if (event.key === 'Escape') screen.point(null);
    else return;
    event.preventDefault();
    changed();
  });

  document.getElementById('edit').addEventListener('click', () => {
    editing = true;
    screen.finish();
    refresh();
  });
  document.getElementById('replay').addEventListener('click', () => {
    screen.replay();
    changed();
  });
  document.getElementById('again').addEventListener('click', () => window.office.send({ type: 'office-run' }));
  last_result.addEventListener('click', () => {
    editing = false;
    refresh();
  });
  window.addEventListener('resize', resize);
  resize();

  window.monitor = {
    mode: () => mode,
    has_result: () => result !== null,
    dirty: () => dirty,
    /** Hasil baru dari aplikasi; false bila bentuknya tidak dikenal. */
    set_result(data) {
      result = usable(data) ? data : null;
      if (!result) return false;
      screen.load(result);
      editing = false;
      return true;
    },
    /** Status terbaru; layar berganti di sini. Galat baru saat hasil masih tampil membuka kembali isiannya. */
    update(is_running, error) {
      running = is_running;
      if (running) editing = false;
      if (error && error !== last_error && result && !running) {
        editing = true;
        screen.finish();
      }
      last_error = error;
      refresh();
    },
    release,
    changed,
    draw(time, count, noise, live, still) {
      dirty = false;
      if (mode === 'form' || mode === '') return;
      context.setTransform(1, 0, 0, 1, 0, 0);
      context.fillStyle = '#131119';
      context.fillRect(0, 0, board.width, board.height);
      if (mode === 'result') screen.draw(context, board.width, board.height, time, still, live);
      else progress_screen(board.width, board.height, count, noise);
    },
  };
})();

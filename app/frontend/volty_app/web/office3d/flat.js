// Mode datar (iOS): monitor yang sama tanpa 3D dan tanpa animasi.
// Isian memakai desk.js, layar hasil memakai result.js, jadi tampilannya identik.
(function () {
  'use strict';

  const canvas = document.getElementById('scene');
  const context = canvas.getContext('2d');
  const nav = document.getElementById('nav');
  const hint = document.getElementById('hint');
  const desk = window.desk;
  const screen = window.result_screen;
  const state = { running: false, raw: '', result: null };
  let view = 'desk';
  let size = [1350, 1000];

  document.body.classList.add('flat');

  function draw() {
    if (!state.result) return;
    context.setTransform(1, 0, 0, 1, 0, 0);
    context.fillStyle = '#131119';
    context.fillRect(0, 0, size[0], size[1]);
    screen.draw(context, size[0], size[1], 0, true);
  }

  function show(next) {
    view = next === 'wall' && state.result ? 'wall' : 'desk';
    desk.root.style.display = view === 'desk' ? 'flex' : 'none';
    canvas.style.display = view === 'wall' ? 'block' : 'none';
    nav.hidden = !state.result;
    nav.replaceChildren(...[['desk', 'Your order'], ['wall', 'Result']].map((item) => {
      const button = document.createElement('button');
      button.type = 'button';
      button.className = 'tab';
      button.textContent = item[1];
      button.setAttribute('aria-pressed', item[0] === view);
      button.addEventListener('click', () => show(item[0]));
      return button;
    }));
    draw();
  }

  function resize() {
    size = window.innerWidth < 600 ? [800, 1300] : [1350, 1000];
    canvas.width = size[0];
    canvas.height = size[1];
    desk.root.classList.toggle('narrow', window.innerWidth < 520);
    draw();
  }

  function scrub(event) {
    const bounds = canvas.getBoundingClientRect();
    // kanvas dipasang dengan object-fit: contain
    const scale = Math.min(bounds.width / size[0], bounds.height / size[1]);
    const x = (event.clientX - bounds.left - (bounds.width - size[0] * scale) / 2) / scale;
    const y = (event.clientY - bounds.top - (bounds.height - size[1] * scale) / 2) / scale;
    if (screen.point(x, y)) draw();
  }

  canvas.addEventListener('pointerdown', scrub);
  canvas.addEventListener('pointermove', scrub);
  canvas.addEventListener('keydown', (event) => {
    const direction = { ArrowLeft: -1, ArrowRight: 1 }[event.key];
    if (!direction) return;
    event.preventDefault();
    screen.step(direction);
    draw();
  });

  window.office.on((data) => {
    if (data.type === 'desk') {
      const loaded = window.office.parse(data.data);
      if (loaded) desk.load(loaded);
    }
    if (data.type === 'market') {
      const list = window.office.parse(data.data);
      if (Array.isArray(list) && list.length) desk.set_market(list);
    }
    if (data.type !== 'simulation') return;
    state.running = data.running === true;
    document.body.style.paddingBottom = Math.max(0, Number(data.inset) || 0) + 'px';
    desk.set_status(state.running, typeof data.error === 'string' ? data.error : '');
    hint.textContent = state.running ? 'Running 5,000 scenarios… ' + (Number(data.progress) || 0) + '%' : '';
    const raw = typeof data.result === 'string' ? data.result : '';
    if (raw === state.raw) return;
    state.raw = raw;
    const result = window.office.parse(raw);
    state.result = result && result.metrics && result.fan ? result : null;
    if (state.result) {
      screen.load(state.result);
      screen.finish();
    }
    show(state.result ? 'wall' : 'desk');
  });

  window.addEventListener('resize', resize);
  document.fonts.load('40px Inter').then(draw);
  resize();
  show('desk');
  window.office.send({ type: 'office-ready' });
})();

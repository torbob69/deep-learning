// Mode datar (iOS): layar utama yang sama tanpa 3D dan tanpa animasi.
// Isian memakai desk.js, progres dan hasil memakai monitor.js, jadi tampilannya identik.
(function () {
  'use strict';

  const desk = window.desk;
  const monitor = window.monitor;
  const replay = window.result_screen;
  const state = { progress: 0, raw: '' };

  document.body.classList.add('flat');
  desk.root.style.display = 'flex';

  function draw() {
    monitor.draw(0, state.progress / 100, 0, 0, true);
  }

  window.addEventListener('monitor-changed', draw);

  function resize() {
    desk.root.classList.toggle('narrow', window.innerWidth < 520);
  }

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
    const running = data.running === true;
    const error = typeof data.error === 'string' ? data.error : '';
    state.progress = Math.max(0, Math.min(100, Number(data.progress) || 0));
    document.body.style.paddingBottom = Math.max(0, Number(data.inset) || 0) + 'px';
    desk.set_status(running, error);
    const raw = typeof data.result === 'string' ? data.result : '';
    if (raw !== state.raw) {
      state.raw = raw;
      if (monitor.set_result(window.office.parse(raw))) replay.finish();
    }
    monitor.update(running, error);
    monitor.changed();
  });

  window.addEventListener('resize', resize);
  document.fonts.load('40px Inter').then(monitor.changed);
  resize();
  window.office.send({ type: 'office-ready' });
})();

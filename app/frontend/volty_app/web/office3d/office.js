// Adegan ilustrasi di halaman Simulator. Angka progres di layar dinding berasal dari aplikasi
// (postMessage); gerak bot hanya hiasan.
(function () {
  'use strict';

  const canvas = document.getElementById('scene');
  const hint = document.getElementById('hint');
  const nav = document.getElementById('nav');
  const desk = window.desk;
  const still = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  const state = { running: false, progress: 0, started: 0, raw: '', result: null, error: '', form: false };
  let clock = 0;
  let market = [];
  let wall_dirty = true;
  let own_dirty = true;
  const fail = () => window.parent.postMessage({ type: 'office-failed' }, window.location.origin);

  let renderer;
  try {
    renderer = new THREE.WebGLRenderer({ canvas: canvas, antialias: true });
  } catch (error) {
    hint.textContent = '3D view is not available in this browser.';
    fail();
    return;
  }
  renderer.setPixelRatio(Math.min(window.devicePixelRatio, 1.75));
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;

  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x0e0e10);
  scene.fog = new THREE.Fog(0x0e0e10, 18, 34);
  const camera = new THREE.PerspectiveCamera(34, 1, 0.1, 100);

  scene.add(new THREE.HemisphereLight(0xcfc6f5, 0x14121c, 0.95));
  const sun = new THREE.DirectionalLight(0xffffff, 0.7);
  sun.position.set(5, 9, 6);
  sun.castShadow = true;
  sun.shadow.mapSize.set(1024, 1024);
  sun.shadow.camera.left = sun.shadow.camera.bottom = -9;
  sun.shadow.camera.right = sun.shadow.camera.top = 9;
  scene.add(sun);
  const glow = new THREE.PointLight(0x6e56cf, 0.9, 14);
  glow.position.set(0, 3.2, -3.4);
  scene.add(glow);

  const material = (color, extra) => new THREE.MeshStandardMaterial(Object.assign({ color: color, roughness: 0.75 }, extra));
  const shell = material(0xd9d6e8);
  const joint = material(0x4a4660);
  const wood = material(0x25222f);
  const metal = material(0x34303f, { metalness: 0.4, roughness: 0.5 });

  function box(width, height, depth, mat, x, y, z, parent) {
    const mesh = new THREE.Mesh(new THREE.BoxGeometry(width, height, depth), mat);
    mesh.position.set(x, y, z);
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    (parent || scene).add(mesh);
    return mesh;
  }

  function cylinder(radius, height, mat, x, y, z, parent) {
    const mesh = new THREE.Mesh(new THREE.CylinderGeometry(radius, radius, height, 20), mat);
    mesh.position.set(x, y, z);
    mesh.castShadow = true;
    (parent || scene).add(mesh);
    return mesh;
  }

  const floor = box(14, 0.2, 15, material(0x17151f), 0, -0.1, 2);
  floor.castShadow = false;
  const grid = new THREE.GridHelper(14, 28, 0x2c2840, 0x201d2e);
  grid.position.set(0, 0.005, 2);
  scene.add(grid);

  // layar berbasis canvas 2D yang digambar ulang berkala
  function screen(width, height, pixels_x, pixels_y, draw) {
    const surface = document.createElement('canvas');
    surface.width = pixels_x;
    surface.height = pixels_y;
    const texture = new THREE.CanvasTexture(surface);
    texture.minFilter = THREE.LinearFilter;
    const mesh = new THREE.Mesh(new THREE.PlaneGeometry(width, height), new THREE.MeshBasicMaterial({ map: texture }));
    const context = surface.getContext('2d');
    return { mesh: mesh, redraw: (time) => { draw(context, pixels_x, pixels_y, time); texture.needsUpdate = true; } };
  }

  // semua angka di monitor dihitung dari harga penutupan sebulan terakhir yang dikirim aplikasi
  const last = (stock) => stock.closes[stock.closes.length - 1];
  const move = (stock, days) => last(stock) / stock.closes[Math.max(0, stock.closes.length - 1 - days)] - 1;
  const signed = (value) => (value >= 0 ? '+' : '−') + Math.abs(value * 100).toFixed(1) + '%';
  const tone = (value) => (value >= 0 ? '#26A69A' : '#EF5350');
  const returns = (stock) => stock.closes.slice(1).map((close, i) => close / stock.closes[i] - 1);
  const average = (values) => values.reduce((a, b) => a + b, 0) / values.length;
  const deviation = (values) => {
    const mean = average(values);
    return Math.sqrt(average(values.map((value) => (value - mean) * (value - mean))));
  };
  const correlation = (a, b) => {
    const n = Math.min(a.length, b.length);
    const x = a.slice(-n), y = b.slice(-n);
    const mx = average(x), my = average(y);
    return average(x.map((value, i) => (value - mx) * (y[i] - my))) / (deviation(x) * deviation(y) || 1);
  };

  function words(context, value, x, y, size, color, weight, align) {
    context.fillStyle = color || '#ADADB8';
    context.font = (weight || 400) + ' ' + size + 'px Inter, system-ui, sans-serif';
    context.textAlign = align || 'left';
    context.fillText(value, x, y);
    context.textAlign = 'left';
  }

  // saham portofolio pengguna didahulukan, lalu saham lain mulai dari urutan yang berbeda per monitor
  function pick(offset, count) {
    const held = desk.draft.holdings.map((holding) => market.find((stock) => stock.ticker === holding.ticker)).filter(Boolean);
    const others = market.filter((stock) => held.indexOf(stock) < 0);
    const start = offset % (others.length || 1);
    return held.concat(others.slice(start), others.slice(0, start)).slice(0, count);
  }

  const panels = [
    function watch(context, offset, cursor) {
      words(context, 'Watch', 14, 28, 20, '#EFEFF1', 600);
      words(context, 'Last', 262, 28, 15, '#ADADB8', 500, 'right');
      words(context, '1D', 386, 28, 15, '#ADADB8', 500, 'right');
      pick(offset, 7).forEach((stock, i) => {
        const y = 62 + i * 27;
        if (i === cursor % 7) { context.fillStyle = '#291F43'; context.fillRect(6, y - 19, 388, 26); }
        words(context, stock.ticker, 14, y, 18, '#EFEFF1', 600);
        words(context, last(stock).toFixed(2), 262, y, 18, '#EFEFF1', 400, 'right');
        words(context, signed(move(stock, 1)), 386, y, 18, tone(move(stock, 1)), 500, 'right');
      });
    },
    function chart(context, offset, cursor) {
      const stock = pick(offset, 1)[0];
      const change = move(stock, stock.closes.length - 1);
      const low = Math.min.apply(null, stock.closes), high = Math.max.apply(null, stock.closes);
      words(context, stock.ticker, 14, 28, 20, '#EFEFF1', 600);
      words(context, '1M ' + signed(change), 386, 28, 17, tone(change), 500, 'right');
      const x = (i) => 14 + i / (stock.closes.length - 1) * 306;
      const y = (value) => 200 - (value - low) / (high - low || 1) * 150;
      context.strokeStyle = '#2F2F35';
      context.lineWidth = 1;
      [low, (low + high) / 2, high].forEach((value) => {
        context.beginPath(); context.moveTo(14, y(value)); context.lineTo(320, y(value)); context.stroke();
        words(context, value.toFixed(0), 386, y(value) + 5, 14, '#ADADB8', 400, 'right');
      });
      context.strokeStyle = tone(change);
      context.lineWidth = 3;
      context.beginPath();
      stock.closes.forEach((value, i) => (i ? context.lineTo(x(i), y(value)) : context.moveTo(x(i), y(value))));
      context.stroke();
      const at = cursor % stock.closes.length;
      context.fillStyle = '#EFEFF1';
      context.beginPath(); context.arc(x(at), y(stock.closes[at]), 4, 0, 7); context.fill();
      words(context, (stock.days[at] || '') + '   ' + stock.closes[at].toFixed(2), 14, 236, 15, '#EFEFF1', 500);
    },
    function matrix(context, offset) {
      const set = pick(offset, 5);
      words(context, 'Correlation, 1M', 14, 28, 20, '#EFEFF1', 600);
      set.forEach((row, i) => {
        words(context, row.ticker, 14, 83 + i * 34, 16, '#EFEFF1', 600);
        words(context, row.ticker, 108 + i * 62, 54, 14, '#ADADB8', 500, 'center');
        set.forEach((column, j) => {
          const value = correlation(returns(row), returns(column));
          context.fillStyle = 'rgba(110, 86, 207, ' + (0.12 + Math.max(0, value) * 0.85) + ')';
          context.fillRect(79 + j * 62, 62 + i * 34, 58, 30);
          words(context, value.toFixed(2), 108 + j * 62, 83 + i * 34, 15, '#EFEFF1', 500, 'center');
        });
      });
    },
    function board(context, offset, cursor) {
      words(context, 'Market, last close', 14, 28, 20, '#EFEFF1', 600);
      market.slice(0, 40).forEach((stock, i) => {
        const x = 8 + (i % 8) * 48.5, y = 42 + Math.floor(i / 8) * 40;
        const change = move(stock, 1);
        context.fillStyle = (change >= 0 ? 'rgba(38, 166, 154, ' : 'rgba(239, 83, 80, ') +
          (0.2 + Math.min(1, Math.abs(change) * 18) * 0.65) + ')';
        context.fillRect(x, y, 46, 37);
        words(context, stock.ticker, x + 23, y + 16, 12, '#EFEFF1', 600, 'center');
        words(context, signed(change), x + 23, y + 30, 11, '#EFEFF1', 400, 'center');
        if (i === (cursor + offset) % 40) { context.strokeStyle = '#EFEFF1'; context.lineWidth = 2; context.strokeRect(x, y, 46, 37); }
      });
    },
    function table_of_returns(context, offset, cursor) {
      words(context, 'Returns', 14, 28, 20, '#EFEFF1', 600);
      [['1W', 168], ['1M', 262], ['Daily σ', 386]].forEach((head) => words(context, head[0], head[1], 28, 15, '#ADADB8', 500, 'right'));
      pick(offset, 7).forEach((stock, i) => {
        const y = 62 + i * 27;
        const week = move(stock, 5), month = move(stock, stock.closes.length - 1);
        if (i === (cursor + 3) % 7) { context.fillStyle = '#1F1F23'; context.fillRect(6, y - 19, 388, 26); }
        words(context, stock.ticker, 14, y, 18, '#EFEFF1', 600);
        words(context, signed(week), 168, y, 17, tone(week), 400, 'right');
        words(context, signed(month), 262, y, 17, tone(month), 400, 'right');
        words(context, (deviation(returns(stock)) * 100).toFixed(2) + '%', 386, y, 17, '#EFEFF1', 400, 'right');
      });
    },
    function tape(context, offset, cursor) {
      const stock = pick(offset, 1)[0];
      words(context, stock.ticker + ' daily closes', 14, 28, 20, '#EFEFF1', 600);
      const days = stock.closes.length - 1;
      for (let i = 0; i < Math.min(7, days); i++) {
        const at = days - ((i + cursor) % days);
        const change = stock.closes[at] / stock.closes[at - 1] - 1;
        const y = 62 + i * 27;
        words(context, stock.days[at] || '', 14, y, 16);
        words(context, stock.closes[at].toFixed(2), 262, y, 17, '#EFEFF1', 400, 'right');
        words(context, signed(change), 386, y, 17, tone(change), 500, 'right');
      }
    },
  ];

  function monitor_content(context, width, height, index, time) {
    context.fillStyle = '#15131d';
    context.fillRect(0, 0, width, height);
    if (!market.length) {
      words(context, 'Connecting to market data…', width / 2, height / 2, 18, '#ADADB8', 400, 'center');
      return;
    }
    const cursor = Math.floor(time * (state.running ? 7 : 0.8)) + index;
    panels[index % panels.length](context, index * 7, cursor);
  }

  const money = (value) => '$' + Math.round(value).toLocaleString('en-US');
  const share_text = (value) => (value * 100).toFixed(1) + '%';

  // seluruh hasil simulasi ada di layar ini; di halaman tidak ada salinannya
  function draw_result(context, width, height, result) {
    const metrics = result.metrics;
    const fan = result.fan;
    const days = fan.p50.length - 1;
    const text = (value, x, y, size, color, weight, align) => {
      context.fillStyle = color || '#ADADB8';
      context.font = (weight || 400) + ' ' + size + 'px Inter, system-ui, sans-serif';
      context.textAlign = align || 'left';
      context.fillText(value, x, y);
      context.textAlign = 'left';
    };

    text('Median result of 5,000 scenarios', 50, 66, 36, '#ADADB8', 500);
    const median = money(metrics.median_final);
    text(median, 50, 176, 108, metrics.median_final >= metrics.start_value ? '#26A69A' : '#EF5350', 500);
    const after = 50 + context.measureText(median).width + 34;
    text('from ' + money(metrics.start_value) + ' invested', after, 138, 32);
    text('over ' + days + ' trading days', after, 178, 32);
    if (result.actual) {
      const values = result.actual.values;
      text('Actual result ' + money(values[values.length - 1]) + ', percentile ' + Math.round(result.actual.percentile) +
        ' of all scenarios', 50, 232, 30, '#EFEFF1', 500);
    }

    [['Chance of loss', metrics.prob_loss, 'ends below the start'], ['VaR 95%', metrics.var_95, 'worst 5% line'],
      ['CVaR 95%', metrics.cvar_95, 'average of worst 5%'], ['Max drawdown', metrics.median_max_drawdown, 'median scenario']]
      .forEach((item, index) => {
        const x = 50 + index * 322;
        text(item[0], x, 300, 30);
        text(share_text(item[1]), x, 366, 58, '#EFEFF1', 500);
        text(item[2], x, 404, 26);
      });

    context.strokeStyle = '#2F2F35';
    context.lineWidth = 2;
    context.beginPath();
    context.moveTo(50, 436);
    context.lineTo(width - 50, 436);
    context.stroke();

    // kipas skenario di kiri
    const actual = result.actual ? result.actual.values : null;
    const all = fan.p5.concat(fan.p95, actual || []);
    const low = Math.min.apply(null, all);
    const high = Math.max.apply(null, all);
    const left = 178, right = 880, top = 478, bottom = height - 100;
    const x = (i) => left + (i / days) * (right - left);
    const y = (value) => bottom - ((value - low) / (high - low || 1)) * (bottom - top);
    [low, (low + high) / 2, high].forEach((value) => {
      context.beginPath();
      context.moveTo(left, y(value));
      context.lineTo(right, y(value));
      context.stroke();
      text(money(value), 50, y(value) + 9, 26);
    });
    [[fan.p5, fan.p95, 'rgba(186, 167, 255, 0.22)'], [fan.p25, fan.p75, 'rgba(186, 167, 255, 0.42)']].forEach((band) => {
      context.beginPath();
      band[1].forEach((value, i) => (i === 0 ? context.moveTo(x(i), y(value)) : context.lineTo(x(i), y(value))));
      for (let i = band[0].length - 1; i >= 0; i--) context.lineTo(x(i), y(band[0][i]));
      context.closePath();
      context.fillStyle = band[2];
      context.fill();
    });
    const stroke = (values, color, dash) => {
      context.beginPath();
      context.setLineDash(dash);
      values.forEach((value, i) => (i === 0 ? context.moveTo(x(i), y(value)) : context.lineTo(x(i), y(value))));
      context.strokeStyle = color;
      context.lineWidth = 5;
      context.stroke();
      context.setLineDash([]);
    };
    stroke(fan.p50, '#EFEFF1', []);
    if (actual) stroke(actual, '#26A69A', [18, 12]);
    text('Start', left, height - 62, 26);
    text('Day ' + days, right, height - 62, 26, '#ADADB8', 400, 'right');
    text('Shaded: 50% and 90% ranges · line: median' + (actual ? ' · dashed: actual' : ''), 50, height - 22, 26);

    // kontribusi risiko di kanan
    const tickers = result.tickers || [];
    const shares = metrics.risk_contribution || [];
    text('Risk contribution', 930, 490, 32, '#EFEFF1', 500);
    text('share of the worst 5% loss', 930, 526, 26);
    if (shares.every((value) => value === 0)) {
      text('No risk contribution.', 930, 580, 28);
      return;
    }
    shares.slice(0, 10).forEach((value, index) => {
      const row = 578 + index * 38;
      text(String(tickers[index] || ''), 930, row, 28, '#EFEFF1', 500);
      if (value < 0) text('hedge', 1060, row, 26, '#26A69A');
      text(Math.round(value * 100) + '%', width - 50, row, 28, '#EFEFF1', 400, 'right');
    });
    if (shares.some((value) => value < 0)) text('Hedge: rises when the portfolio falls.', 930, height - 62, 26);
  }

  // layar dinding: progres asli selama berjalan, hasil setelah selesai
  const wall = screen(6.2, 4.6, 1350, 1000, (context, width, height, time) => {
    context.fillStyle = '#131119';
    context.fillRect(0, 0, width, height);
    if (state.result && !state.running) {
      draw_result(context, width, height, state.result);
      return;
    }
    // angka di layar naik halus selama 3 detik, tidak pernah mendahului progres asli
    const share = Math.max(0, Math.min(state.progress / 100, (time - state.started) / 3));
    context.fillStyle = '#EFEFF1';
    context.font = '500 66px Inter, system-ui, sans-serif';
    context.fillText(state.running ? 'Running simulation' : 'Trading floor is ready', 56, 110);
    context.fillStyle = '#ADADB8';
    context.font = '46px Inter, system-ui, sans-serif';
    context.fillText(
      state.running ? Math.round(share * 5000).toLocaleString('en-US') + ' of 5,000 scenarios' : 'Waiting for your order',
      56, 180);

    const origin = height * 0.66;
    const paths = 26;
    const reach = state.running ? Math.max(share, 0.04) : 0.16;
    for (let p = 0; p < paths; p++) {
      const drift = (p / (paths - 1) - 0.5) * 2;
      context.beginPath();
      context.moveTo(56, origin);
      for (let i = 1; i <= 40 * reach; i++) {
        const spread = Math.sqrt(i / 40) * drift * height * 0.27;
        const noise = Math.sin(i * 0.9 + p * 7 + (state.running ? time * 4 : 0)) * 10;
        context.lineTo(56 + (i / 40) * (width - 112), origin + spread + noise);
      }
      context.strokeStyle = Math.abs(drift) < 0.12 ? '#EFEFF1' : 'rgba(186, 167, 255, 0.38)';
      context.lineWidth = Math.abs(drift) < 0.12 ? 6 : 3;
      context.stroke();
    }
  });
  wall.mesh.material.map.anisotropy = renderer.capabilities.getMaxAnisotropy();
  const frame_back = box(6.55, 4.95, 0.16, metal, 0, 3.5, -4.9);
  frame_back.receiveShadow = false;
  wall.mesh.position.set(0, 3.5, -4.81);
  scene.add(wall.mesh);
  box(0.25, 1.1, 0.25, metal, -2.6, 0.55, -4.9);
  box(0.25, 1.1, 0.25, metal, 2.6, 0.55, -4.9);

  const monitors = [];

  const trousers = material(0x23202c);
  const shoe = material(0x121016);
  const cloth = { white: material(0xe9e7f2), lilac: material(0xb9aee6), slate: material(0x7d8296), navy: material(0x2b3050), plum: material(0x3b2d57) };
  const tie_violet = material(0x6e56cf);
  const tie_dark = material(0x1f1b2e);

  function limb(parent, width, length, depth, mat, x, y, z) {
    const pivot = new THREE.Group();
    pivot.position.set(x, y, z);
    box(width, length, depth, mat, 0, -length / 2, 0, pivot);
    parent.add(pivot);
    return pivot;
  }

  /** Robot berpakaian kantor. Hadap depan = sumbu -z. */
  function make_worker(look, seated) {
    const bot = new THREE.Group();
    const eye = new THREE.MeshBasicMaterial({ color: look.accent });
    const top = look.jacket || look.shirt;

    box(0.4, 0.14, 0.27, trousers, 0, 0.62, 0, bot);
    const legs = [-0.11, 0.11].map((x) => {
      if (seated) {
        box(0.15, 0.14, 0.42, trousers, x, 0.6, -0.2, bot);
        box(0.13, 0.5, 0.13, trousers, x, 0.32, -0.4, bot);
        box(0.15, 0.08, 0.26, shoe, x, 0.05, -0.45, bot);
        return null;
      }
      const leg = limb(bot, 0.15, 0.56, 0.15, trousers, x, 0.6, 0);
      box(0.16, 0.08, 0.25, shoe, 0, -0.56, -0.04, leg);
      return leg;
    });

    const torso = new THREE.Mesh(new THREE.CylinderGeometry(0.27, 0.2, 0.52, 24), top);
    torso.position.y = 0.94;
    torso.scale.z = 0.78;
    torso.castShadow = true;
    bot.add(torso);
    if (look.jacket) box(0.13, 0.4, 0.02, look.shirt, 0, 0.98, -0.2, bot);
    box(0.36, 0.05, 0.2, shoe, 0, 0.69, 0, bot);
    box(0.07, 0.07, 0.03, look.tie, 0, 1.15, -0.215, bot);
    box(0.08, 0.3, 0.02, look.tie, 0, 0.97, -0.222, bot);
    [-1, 1].forEach((side) => {
      box(0.1, 0.05, 0.05, look.shirt, side * 0.07, 1.19, -0.19, bot).rotation.z = side * 0.5;
    });
    // kartu pegawai dengan tali
    box(0.012, 0.2, 0.01, tie_violet, 0.12, 1.07, -0.205, bot).rotation.z = 0.12;
    box(0.1, 0.13, 0.012, cloth.white, 0.135, 0.92, -0.212, bot);
    box(0.1, 0.03, 0.014, tie_violet, 0.135, 0.965, -0.213, bot);

    const head = new THREE.Group();
    head.position.set(0, 1.44, 0);
    cylinder(0.07, 0.1, joint, 0, -0.21, 0, head);
    box(0.46, 0.34, 0.38, shell, 0, 0, 0, head);
    box(0.37, 0.18, 0.02, joint, 0, 0, -0.195, head);
    const eyes = [-0.085, 0.085].map((x) => box(0.065, 0.065, 0.01, eye, x, 0, -0.212, head));
    const band = new THREE.Mesh(new THREE.TorusGeometry(0.255, 0.018, 8, 24, Math.PI), shoe);
    band.position.y = 0.02;
    head.add(band);
    [-1, 1].forEach((side) => { cylinder(0.08, 0.06, shoe, side * 0.25, 0.01, 0, head).rotation.z = Math.PI / 2; });
    box(0.018, 0.018, 0.24, shoe, -0.25, -0.07, -0.1, head);
    box(0.06, 0.035, 0.035, tie_violet, -0.22, -0.08, -0.22, head);
    bot.add(head);

    const arms = [-1, 1].map((side) => {
      const shoulder = limb(bot, 0.11, 0.32, 0.12, top, side * 0.31, 1.13, 0);
      const fore = new THREE.Group();
      fore.position.set(0, -0.32, 0);
      box(0.1, 0.1, 0.3, top, 0, 0, -0.13, fore);
      box(0.105, 0.105, 0.03, look.shirt, 0, 0, -0.275, fore);
      box(0.08, 0.05, 0.1, shell, 0, 0, -0.34, fore);
      shoulder.add(fore);
      return { shoulder: shoulder, fore: fore, side: side };
    });
    return { group: bot, head: head, eyes: eyes, arms: arms, legs: legs };
  }

  const tasks = [
    'Replaying real past days', 'Scaling to the volatility forecast', 'Counting losing scenarios',
    'Sorting for VaR 95%', 'Measuring drawdowns', 'Splitting risk by stock',
  ];
  const looks = [
    { accent: 0xbaa7ff, shirt: cloth.white, jacket: cloth.navy, tie: tie_violet },
    { accent: 0x26a69a, shirt: cloth.lilac, tie: tie_dark },
    { accent: 0xbaa7ff, shirt: cloth.white, tie: tie_violet },
    { accent: 0xef5350, shirt: cloth.white, jacket: cloth.plum, tie: tie_violet },
    { accent: 0x26a69a, shirt: cloth.slate, tie: tie_dark },
    { accent: 0xbaa7ff, shirt: cloth.white, jacket: cloth.slate, tie: tie_dark },
  ];
  const bots = [];

  function office_chair(parent) {
    box(0.46, 0.08, 0.44, shoe, 0, 0.49, 0.06, parent);
    box(0.42, 0.5, 0.07, shoe, 0, 0.86, 0.3, parent);
    cylinder(0.035, 0.4, metal, 0, 0.26, 0.06, parent);
    [0, 1, 2].forEach((i) => { box(0.52, 0.04, 0.06, metal, 0, 0.06, 0.06, parent).rotation.y = i * Math.PI / 3; });
  }

  function table(parent, width) {
    box(width, 0.08, 0.9, wood, 0, 0.74, -0.58, parent);
    [-1, 1].forEach((side) => box(0.07, 0.74, 0.8, metal, side * (width / 2 - 0.08), 0.37, -0.58, parent));
    box(0.62, 0.03, 0.24, metal, 0, 0.8, -0.38, parent);
    box(0.09, 0.02, 0.13, metal, 0.48, 0.79, -0.36, parent);
    cylinder(0.055, 0.13, cloth.lilac, -width / 2 + 0.25, 0.85, -0.3, parent);
    box(0.24, 0.02, 0.32, cloth.white, width / 2 - 0.3, 0.79, -0.45, parent).rotation.y = 0.2;
  }

  // meja samping memperlihatkan layarnya; dua meja tengah menghadap kamera supaya pakaiannya terlihat
  const stations = [];
  [[-4.3, -2.1, 48], [-1.5, -2.7, 172], [4.3, -2.1, -48], [-4.0, 1.4, 55], [1.5, -2.7, -172], [4.0, 1.4, -55]]
    .forEach((place, index) => {
      const station = new THREE.Group();
      station.position.set(place[0], 0, place[1]);
      station.rotation.y = place[2] * Math.PI / 180;
      scene.add(station);
      stations.push(station);
      const facing = Math.abs(place[2]) > 90;
      table(station, facing ? 2.3 : 2.1);
      office_chair(station);

      (facing ? [-0.66, 0.66] : [-0.5, 0.5]).forEach((x, side) => {
        const number = index * 2 + side;
        const display = screen(0.96, 0.6, 400, 250, (context, width, height, time) =>
          monitor_content(context, width, height, number, time));
        const stand = new THREE.Group();
        stand.position.set(x, 1.23, -0.86);
        stand.rotation.y = -x * 0.42;
        box(1.01, 0.65, 0.05, metal, 0, 0, -0.03, stand);
        display.mesh.position.z = 0.001;
        stand.add(display.mesh);
        box(0.06, 0.16, 0.06, metal, 0, -0.38, -0.03, stand);
        station.add(stand);
        monitors.push(display);
      });

      const bot = make_worker(looks[index], true);
      bot.group.position.set(0, 0, 0.08);
      station.add(bot.group);
      bot.seed = index * 1.3;
      bots.push(bot);
    });

  // kurir yang mondar-mandir membawa laporan saat simulasi berjalan
  const runner = make_worker({ accent: 0xefeff1, shirt: cloth.white, jacket: cloth.navy, tie: tie_violet }, false);
  const paper = box(0.34, 0.42, 0.03, cloth.white, 0, 0.92, -0.44, runner.group);
  scene.add(runner.group);

  // meja pengguna: monitor besar yang menjadi tiket order
  const monitor_width = 3.4;
  const monitor_height = 2.2;
  const monitor_center = new THREE.Vector3(0, 2.05, 4.2);
  const own_desk = new THREE.Group();
  own_desk.position.set(0, 0, 4.85);
  scene.add(own_desk);
  table(own_desk, 4.2);
  // monitor turun ke dalam meja saat ditinggalkan, supaya tidak menutupi lantai
  const lift = new THREE.Group();
  scene.add(lift);
  box(monitor_width + 0.12, monitor_height + 0.12, 0.08, metal, 0, monitor_center.y, 4.15, lift);
  box(0.16, 0.3, 0.1, metal, 0, 0.86, 4.12, lift);
  let raised = 0;
  // gambar di tekstur ini hanya terlihat saat kamera jauh; di meja ditutup isian HTML
  const own = screen(monitor_width, monitor_height, 680, 440, (context, width, height) => {
    context.fillStyle = '#0E0E10';
    context.fillRect(0, 0, width, height);
    words(context, 'Your portfolio', 28, 54, 30, '#EFEFF1', 600);
    desk.draft.holdings.slice(0, 8).forEach((holding, i) => {
      words(context, holding.ticker, 28, 106 + i * 42, 28, '#EFEFF1', 600);
      words(context, '$' + holding.usd, width - 28, 106 + i * 42, 28, '#EFEFF1', 400, 'right');
    });
  });
  own.mesh.position.copy(monitor_center);
  lift.add(own.mesh);

  // kamera: meja (isi order), lantai (lihat tim bekerja), layar dinding (baca hasil)
  let azimuth = 0.36;
  let view = 'floor';
  let blend = 1;
  const from = { position: new THREE.Vector3(), target: new THREE.Vector3() };
  const shown = { position: new THREE.Vector3(), target: new THREE.Vector3() };
  let drag = null;
  let moved = 0;
  let desk_width = 0;
  let desk_height = 0;
  let watching = 0;

  function pose(name) {
    const half = Math.tan(THREE.MathUtils.degToRad(camera.fov / 2));
    if (name === 'desk') {
      // kamera tegak lurus ke monitor, jadi isian tampil sebagai persegi yang tajam
      const distance = Math.max(monitor_height / (2 * half * 0.76), monitor_width / (2 * half * camera.aspect * 0.94));
      const y = monitor_center.y + 0.18 * half * distance;
      return { position: new THREE.Vector3(0, y, monitor_center.z + distance), target: new THREE.Vector3(0, y, monitor_center.z) };
    }
    if (name === 'wall') {
      // ruang tambahan di atas untuk tombol kamera
      const distance = Math.max(3.2 / (half * camera.aspect), 2.65 / half);
      return { position: new THREE.Vector3(0, 3.65, -4.81 + distance), target: new THREE.Vector3(0, 3.65, -4.81) };
    }
    if (name === 'station') {
      const distance = Math.max(1.12 / (half * camera.aspect), 0.52 / half);
      const station = stations[watching];
      station.updateMatrixWorld();
      return {
        position: station.localToWorld(new THREE.Vector3(0, 1.5, -0.86 + distance)),
        target: station.localToWorld(new THREE.Vector3(0, 1.22, -0.86)),
      };
    }
    const distance = camera.aspect < 1.15 ? 16 : 12.4;
    const sway = still || drag !== null ? 0 : Math.sin(clock * 0.18) * 0.07;
    const angle = azimuth + sway;
    return {
      position: new THREE.Vector3(Math.sin(angle) * distance, distance * 0.46, Math.cos(angle) * distance),
      target: new THREE.Vector3(0, 1.9, -0.8),
    };
  }

  function render_nav() {
    const items = [['desk', 'Your desk', state.form], ['floor', 'Floor', true], ['wall', 'Result', Boolean(state.result)]]
      .filter((item) => item[2]);
    nav.hidden = items.length < 2;
    const key = view + items.map((item) => item[0]).join();
    // tombol hanya dibangun ulang saat berubah, supaya fokus keyboard tidak hilang
    if (nav.dataset.key !== key) {
      nav.dataset.key = key;
      nav.replaceChildren(...items.map((item) => {
        const button = document.createElement('button');
        button.type = 'button';
        button.className = 'tab';
        button.textContent = item[1];
        button.setAttribute('aria-pressed', item[0] === view);
        button.addEventListener('click', () => go(item[0]));
        return button;
      }));
    }
    hint.textContent = view === 'floor' ? 'Drag to rotate · click a colleague to see their screens'
      : view === 'station' ? (state.running ? tasks[watching] : 'Closing prices, past month') : '';
  }

  function go(name) {
    if (name !== view) {
      from.position.copy(shown.position);
      from.target.copy(shown.target);
      view = name;
      blend = still ? 1 : 0;
      if (desk.root.contains(document.activeElement)) document.activeElement.blur();
    }
    render_nav();
    if (still) redraw_once();
  }

  function place_camera() {
    const goal = pose(view);
    const eased = blend < 0.5 ? 4 * blend * blend * blend : 1 - Math.pow(-2 * blend + 2, 3) / 2;
    shown.position.lerpVectors(from.position, goal.position, eased);
    shown.target.lerpVectors(from.target, goal.target, eased);
    camera.position.copy(shown.position);
    camera.lookAt(shown.target);
    camera.updateMatrixWorld();
    scene.fog.far = view === 'floor' ? 36 : 54;
  }

  // tempelkan elemen HTML ke empat sudut bidang monitor (homografi persegi -> segiempat)
  function place_desk() {
    const visible = state.form && view === 'desk' && blend > 0.55;
    desk.root.style.display = visible ? 'flex' : 'none';
    if (!visible) return;
    desk.root.style.opacity = Math.min(1, (blend - 0.55) / 0.35);
    desk.root.style.pointerEvents = blend === 1 ? 'auto' : 'none';
    const width = canvas.clientWidth, height = canvas.clientHeight;
    const [p0, p1, p2, p3] = [[-1, 1], [1, 1], [1, -1], [-1, -1]].map((corner) => {
      const point = new THREE.Vector3(corner[0] * monitor_width / 2, corner[1] * monitor_height / 2, 0.002)
        .add(monitor_center).project(camera);
      return [(point.x + 1) / 2 * width, (1 - point.y) / 2 * height];
    });
    const dx1 = p1[0] - p2[0], dx2 = p3[0] - p2[0], dx3 = p0[0] - p1[0] + p2[0] - p3[0];
    const dy1 = p1[1] - p2[1], dy2 = p3[1] - p2[1], dy3 = p0[1] - p1[1] + p2[1] - p3[1];
    const det = dx1 * dy2 - dx2 * dy1;
    const g = (dx3 * dy2 - dx2 * dy3) / det, h = (dx1 * dy3 - dx3 * dy1) / det;
    const a = p1[0] - p0[0] + g * p1[0], b = p3[0] - p0[0] + h * p3[0];
    const d = p1[1] - p0[1] + g * p1[1], e = p3[1] - p0[1] + h * p3[1];
    desk.root.style.transform = 'matrix3d(' + [a / desk_width, d / desk_width, 0, g / desk_width,
      b / desk_height, e / desk_height, 0, h / desk_height, 0, 0, 1, 0, p0[0], p0[1], 0, 1].join(',') + ')';
  }

  function resize() {
    const width = canvas.clientWidth || 1;
    const height = canvas.clientHeight || 1;
    renderer.setSize(width, height, false);
    camera.aspect = width / height;
    camera.updateProjectionMatrix();
    // ukuran asli isian = ukuran monitor di layar saat duduk di meja, jadi tidak diskalakan
    const half = Math.tan(THREE.MathUtils.degToRad(camera.fov / 2));
    const distance = pose('desk').position.z - monitor_center.z;
    desk_height = Math.round(monitor_height / (2 * half * distance) * height);
    desk_width = Math.round(desk_height * monitor_width / monitor_height);
    desk.root.style.width = desk_width + 'px';
    desk.root.style.height = desk_height + 'px';
  }

  function animate_bots(time) {
    const pace = state.running ? 11 : 2.6;
    bots.forEach((bot, index) => {
      const t = time * pace + bot.seed * 4;
      bot.arms.forEach((arm) => {
        arm.shoulder.rotation.x = 0.5 + Math.sin(t + arm.side) * (state.running ? 0.11 : 0.05);
        arm.shoulder.rotation.z = 0;
        arm.fore.rotation.x = Math.sin(t * 1.3 + arm.side * 2) * 0.1 - 0.12;
      });
      const look = Math.sin(time * (state.running ? 1.7 : 0.5) + index * 2);
      bot.head.rotation.y = look * (state.running ? 0.42 : 0.22);
      bot.head.rotation.x = state.running ? Math.sin(t * 0.5) * 0.06 : 0;
      const blink = (time + index * 0.9) % 4.2 < 0.12 ? 0.15 : 1;
      bot.eyes.forEach((eye) => { eye.scale.y = blink; });
    });

    const walking = state.running && !still;
    const phase = (time * 0.22) % 1;
    const x = walking ? Math.sin(phase * Math.PI * 2) * 2.9 : 1.9;
    // berbalik arah secara halus di ujung lintasan
    const heading = walking ? -Math.PI / 2 * Math.max(-1, Math.min(1, Math.cos(phase * Math.PI * 2) * 5)) : Math.PI * 1.08;
    runner.group.position.set(x, walking ? Math.abs(Math.sin(time * 7)) * 0.03 : 0, walking ? -0.5 : 0.5);
    runner.group.rotation.y = heading;
    runner.legs.forEach((leg, i) => { leg.rotation.x = walking ? Math.sin(time * 7 + i * Math.PI) * 0.45 : 0; });
    runner.arms.forEach((arm) => { arm.shoulder.rotation.x = 0.7; arm.fore.rotation.x = 0.35; });
    paper.visible = walking;
  }

  let previous = null;
  let frame = 0;
  let next_monitor = 0;
  let paint_all = true;

  function render(now) {
    const step = previous === null ? 0 : Math.min((now - previous) / 1000, 0.05);
    previous = now;
    clock += step;
    blend = Math.min(1, blend + step / 1.5);
    const time = still ? 0 : clock;
    animate_bots(time);
    place_camera();
    const wanted = view === 'desk' ? 1 : 0;
    raised = still ? wanted : raised + Math.max(-step / 0.9, Math.min(step / 0.9, wanted - raised));
    lift.position.y = -(1 - raised * raised * (3 - 2 * raised)) * (monitor_height + 0.2);
    lift.visible = raised > 0;
    // pegawai yang layarnya sedang dilihat tidak boleh menghalangi pandangan
    bots.forEach((bot, index) => { bot.group.visible = !(view === 'station' && index === watching && blend > 0.5); });
    // unggah tekstur dicicil satu per satu supaya gerak tidak tersendat
    if (paint_all || still) {
      monitors.forEach((monitor) => monitor.redraw(time));
      paint_all = false;
    } else if (frame % 2 === 0) {
      monitors[next_monitor].redraw(time);
      next_monitor = (next_monitor + 1) % monitors.length;
    }
    if (wall_dirty || (state.running && frame % 2 === 1)) {
      wall.redraw(time);
      wall_dirty = false;
    }
    if (own_dirty) {
      own.redraw(time);
      own_dirty = false;
    }
    frame++;
    renderer.render(scene, camera);
    place_desk();
  }

  function loop(now) {
    render(now);
    requestAnimationFrame(loop);
  }

  // saat pengguna mematikan animasi, adegan hanya digambar ulang ketika ada perubahan
  function redraw_once() {
    requestAnimationFrame(render);
  }

  canvas.addEventListener('pointerdown', (event) => {
    drag = event.clientX;
    moved = 0;
    canvas.classList.add('dragging');
    canvas.setPointerCapture(event.pointerId);
  });
  canvas.addEventListener('pointermove', (event) => {
    if (drag === null) return;
    const delta = event.clientX - drag;
    drag = event.clientX;
    moved += Math.abs(delta);
    if (moved <= 6) return;
    if (view !== 'floor') go('floor');
    azimuth -= delta * 0.008;
    if (still) redraw_once();
  });
  canvas.addEventListener('pointerup', (event) => {
    drag = null;
    canvas.classList.remove('dragging');
    if (moved > 6) return;
    if (view === 'wall') return go(state.form ? 'desk' : 'floor');
    if (view === 'station') return go('floor');
    const bounds = canvas.getBoundingClientRect();
    const pointer = new THREE.Vector2(
      ((event.clientX - bounds.left) / bounds.width) * 2 - 1,
      -((event.clientY - bounds.top) / bounds.height) * 2 + 1);
    const ray = new THREE.Raycaster();
    ray.setFromCamera(pointer, camera);
    if (state.result && !state.running && ray.intersectObject(wall.mesh)[0]) return go('wall');
    if (state.form && view === 'floor' && ray.intersectObject(own_desk, true)[0]) return go('desk');
    const hit = ray.intersectObjects(stations, true)[0];
    if (!hit) return;
    let node = hit.object;
    while (stations.indexOf(node) < 0) node = node.parent;
    watching = stations.indexOf(node);
    go('station');
  });

  function parse(raw) {
    try {
      return raw ? JSON.parse(raw) : null;
    } catch (error) {
      return null;
    }
  }

  function on_status(data) {
    const was_running = state.running;
    const had_form = state.form;
    state.running = data.running === true;
    state.progress = Math.max(0, Math.min(100, Number(data.progress) || 0));
    state.form = data.form === true;
    if (state.running && !was_running) state.started = still ? -3 : clock;
    desk.set_status(state.running, typeof data.error === 'string' ? data.error : '');
    const raw = typeof data.result === 'string' ? data.result : '';
    let next = null;
    if (raw !== state.raw) {
      state.raw = raw;
      const result = parse(raw);
      state.result = result && result.metrics && result.fan ? result : null;
      wall_dirty = true;
      if (state.result) next = 'wall';
    }
    if (state.running && !was_running) next = 'floor';
    else if (!state.running && was_running && !state.result) next = state.form ? 'desk' : 'floor';
    else if (!next && !state.running && state.form !== had_form) next = state.form ? 'desk' : 'floor';
    if (state.running !== was_running) wall_dirty = true;
    if (!next && ((view === 'wall' && !state.result) || (view === 'desk' && !state.form))) next = 'floor';
    go(next || view);
  }

  window.addEventListener('message', (event) => {
    if (event.origin !== window.location.origin || !event.data) return;
    const data = event.data;
    if (data.type === 'simulation') on_status(data);
    if (data.type === 'desk') {
      const loaded = parse(data.data);
      if (loaded) desk.load(loaded);
    }
    if (data.type === 'market') {
      const list = parse(data.data);
      if (!Array.isArray(list) || !list.length) return;
      market = list;
      desk.set_market(list);
      paint_all = true;
    }
    if (still) redraw_once();
  });

  window.addEventListener('desk-changed', () => {
    own_dirty = true;
    paint_all = true;
    if (still) redraw_once();
  });

  window.addEventListener('resize', () => {
    resize();
    if (still) redraw_once();
  });

  // canvas 2D tidak menggambar ulang sendiri saat font selesai dimuat
  document.fonts.load('40px Inter').then(() => {
    wall_dirty = own_dirty = paint_all = true;
    if (still) redraw_once();
  });

  resize();
  const start = pose('floor');
  shown.position.copy(start.position);
  shown.target.copy(start.target);
  from.position.copy(start.position);
  from.target.copy(start.target);
  render_nav();
  if (still) redraw_once(); else requestAnimationFrame(loop);
  // aplikasi baru memindahkan hasil ke layar ini setelah adegan terbukti jalan
  window.parent.postMessage({ type: 'office-ready' }, window.location.origin);
})();

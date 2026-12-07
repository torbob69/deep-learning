// Adegan ilustrasi di halaman Simulator. Angka progres di layar dinding berasal dari aplikasi
// (postMessage); gerak bot hanya hiasan.
(function () {
  'use strict';

  const canvas = document.getElementById('scene');
  const bubble = document.getElementById('bubble');
  const still = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  const state = { running: false, progress: 0, started: 0, raw: '', result: null };
  const hint = document.getElementById('hint');
  // 0 = melihat ruangan, 1 = menempel ke layar dinding
  let zoom = 0;
  let zoom_target = 0;
  let wall_dirty = true;

  let renderer;
  try {
    renderer = new THREE.WebGLRenderer({ canvas: canvas, antialias: true });
  } catch (error) {
    document.getElementById('hint').textContent = '3D view is not available in this browser.';
    return;
  }
  renderer.setPixelRatio(Math.min(window.devicePixelRatio, 2));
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

  const floor = box(14, 0.2, 11, material(0x17151f), 0, -0.1, 0);
  floor.castShadow = false;
  const grid = new THREE.GridHelper(14, 28, 0x2c2840, 0x201d2e);
  grid.position.y = 0.005;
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

  function line_chart(context, width, height, seed, time) {
    context.fillStyle = '#15131d';
    context.fillRect(0, 0, width, height);
    const speed = state.running ? 5 : 0.7;
    let last = height / 2;
    context.beginPath();
    for (let i = 0; i <= 24; i++) {
      const wave = Math.sin(i * 0.55 + seed * 3 + time * speed) + Math.sin(i * 1.7 + seed + time * speed * 0.6) * 0.5;
      last = height / 2 + wave * height * 0.2;
      const x = (i / 24) * width;
      if (i === 0) context.moveTo(x, last); else context.lineTo(x, last);
    }
    context.strokeStyle = last < height / 2 ? '#26A69A' : '#EF5350';
    context.lineWidth = 3;
    context.stroke();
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
      state.running ? Math.round(share * 5000).toLocaleString('en-US') + ' of 5,000 scenarios' : 'Waiting for your portfolio',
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

  function make_bot(accent) {
    const bot = new THREE.Group();
    const eye = new THREE.MeshBasicMaterial({ color: accent });
    cylinder(0.26, 0.56, shell, 0, 0.9, 0, bot);
    box(0.3, 0.07, 0.02, new THREE.MeshBasicMaterial({ color: accent }), 0, 0.98, -0.262, bot);
    const head = new THREE.Group();
    head.position.set(0, 1.42, 0);
    box(0.5, 0.36, 0.42, shell, 0, 0, 0, head);
    box(0.4, 0.17, 0.02, joint, 0, 0.01, -0.215, head);
    const eyes = [-0.09, 0.09].map((x) => box(0.07, 0.07, 0.01, eye, x, 0.01, -0.232, head));
    cylinder(0.012, 0.14, joint, 0, 0.25, 0, head);
    const tip = new THREE.Mesh(new THREE.SphereGeometry(0.035, 10, 10), eye);
    tip.position.y = 0.34;
    head.add(tip);
    bot.add(head);
    const arms = [-1, 1].map((side) => {
      const shoulder = new THREE.Group();
      shoulder.position.set(side * 0.32, 1.08, 0);
      box(0.1, 0.34, 0.1, joint, 0, -0.17, 0, shoulder);
      const fore = new THREE.Group();
      fore.position.set(0, -0.34, 0);
      box(0.09, 0.09, 0.34, shell, 0, 0, -0.15, fore);
      shoulder.add(fore);
      bot.add(shoulder);
      return { shoulder: shoulder, fore: fore, side: side };
    });
    return { group: bot, head: head, eyes: eyes, arms: arms, wave: 0 };
  }

  const tasks = [
    'Replaying real past days', 'Scaling to the volatility forecast', 'Counting losing scenarios',
    'Sorting for VaR 95%', 'Measuring drawdowns', 'Splitting risk by stock',
  ];
  const accents = [0xbaa7ff, 0x26a69a, 0xbaa7ff, 0xef5350, 0x26a69a, 0xbaa7ff];
  const bots = [];

  [[-3.6, -1.9], [0, -1.9], [3.6, -1.9], [-3.6, 1.5], [0, 1.5], [3.6, 1.5]].forEach((place, index) => {
    const desk = new THREE.Group();
    desk.position.set(place[0], 0, place[1]);
    scene.add(desk);
    box(1.9, 0.08, 0.9, wood, 0, 0.74, -0.5, desk);
    [[-0.88, -0.9], [0.88, -0.9], [-0.88, -0.1], [0.88, -0.1]].forEach((leg) => box(0.07, 0.74, 0.07, metal, leg[0], 0.37, leg[1], desk));
    box(0.62, 0.03, 0.24, metal, 0, 0.8, -0.34, desk);

    [-0.44, 0.44].forEach((x, side) => {
      const display = screen(0.74, 0.44, 148, 88, (context, width, height, time) =>
        line_chart(context, width, height, index * 2 + side, time));
      const stand = new THREE.Group();
      stand.position.set(x, 1.14, -0.76);
      stand.rotation.y = -x * 0.45;
      box(0.8, 0.5, 0.05, metal, 0, 0, -0.03, stand);
      display.mesh.position.z = 0.001;
      stand.add(display.mesh);
      box(0.06, 0.14, 0.06, metal, 0, -0.3, -0.03, stand);
      desk.add(stand);
      monitors.push(display);
    });

    cylinder(0.24, 0.1, joint, 0, 0.52, 0.18, desk);
    cylinder(0.04, 0.5, metal, 0, 0.25, 0.18, desk);
    const bot = make_bot(accents[index]);
    bot.group.position.set(0, 0, 0.14);
    bot.group.userData.index = index;
    desk.add(bot.group);
    bot.seed = index * 1.3;
    bots.push(bot);
  });

  // kurir yang mondar-mandir membawa laporan saat simulasi berjalan
  const runner = make_bot(0xefeff1);
  const paper = box(0.34, 0.42, 0.03, material(0xf4f2ff), 0, 0.9, -0.36, runner.group);
  scene.add(runner.group);

  let azimuth = 0.42;
  let drag = null;
  let moved = 0;
  let picked = null;
  let picked_until = 0;

  const room_target = new THREE.Vector3(0, 1.7, -0.9);
  const wall_target = new THREE.Vector3(0, 3.5, -4.81);

  function place_camera(time) {
    const sway = still || drag !== null ? 0 : Math.sin(time * 0.18) * 0.08;
    const distance = camera.aspect < 1.15 ? 15.5 : 12.4;
    const angle = azimuth + sway;
    const room = new THREE.Vector3(Math.sin(angle) * distance, distance * 0.47, Math.cos(angle) * distance);

    // jarak supaya seluruh layar dinding pas di bingkai, selebar atau setinggi apa pun adegannya
    const half = Math.tan(THREE.MathUtils.degToRad(camera.fov / 2));
    const close = Math.max(3.2 / (half * camera.aspect), 2.4 / half);
    const front = new THREE.Vector3(0, 3.5, wall_target.z + close);

    const eased = zoom < 0.5 ? 4 * zoom * zoom * zoom : 1 - Math.pow(-2 * zoom + 2, 3) / 2;
    camera.position.lerpVectors(room, front, eased);
    camera.lookAt(new THREE.Vector3().lerpVectors(room_target, wall_target, eased));
    scene.fog.far = 34 + eased * 20;
  }

  function set_zoom(target) {
    zoom_target = target;
    if (still) zoom = target;
    hint.textContent = target === 1 ? 'Click to look around the floor'
      : state.result && !state.running ? 'Drag to rotate · click the screen to read the result' : 'Drag to rotate · click a bot';
  }

  function resize() {
    const width = canvas.clientWidth || 1;
    const height = canvas.clientHeight || 1;
    renderer.setSize(width, height, false);
    camera.aspect = width / height;
    camera.updateProjectionMatrix();
  }

  function animate_bots(time) {
    const pace = state.running ? 15 : 3.2;
    bots.forEach((bot, index) => {
      const t = time * pace + bot.seed * 4;
      const waving = bot.wave > time;
      bot.arms.forEach((arm) => {
        arm.shoulder.rotation.x = 0.42 + Math.sin(t + arm.side) * (state.running ? 0.16 : 0.07);
        arm.shoulder.rotation.z = 0;
        arm.fore.rotation.x = Math.sin(t * 1.3 + arm.side * 2) * 0.14 - 0.1;
        if (waving && arm.side === 1) {
          arm.shoulder.rotation.x = 0;
          arm.shoulder.rotation.z = 2.4 + Math.sin(time * 11) * 0.25;
        }
      });
      const look = Math.sin(time * (state.running ? 2.6 : 0.5) + index * 2);
      bot.head.rotation.y = waving ? Math.PI * 0.85 : look * (state.running ? 0.42 : 0.22);
      bot.head.rotation.x = state.running ? Math.sin(t * 0.5) * 0.06 : 0;
      const blink = (time + index * 0.9) % 4.2 < 0.12 ? 0.15 : 1;
      bot.eyes.forEach((eye) => { eye.scale.y = blink; });
    });

    const walking = state.running && !still;
    const phase = (time * 0.22) % 1;
    const x = walking ? Math.sin(phase * Math.PI * 2) * 5.2 : 5.6;
    const heading = walking ? (Math.cos(phase * Math.PI * 2) > 0 ? -Math.PI / 2 : Math.PI / 2) : Math.PI * 0.25;
    runner.group.position.set(x, walking ? Math.abs(Math.sin(time * 9)) * 0.06 : 0, walking ? -0.2 : 3.6);
    runner.group.rotation.y = heading;
    runner.arms.forEach((arm) => { arm.shoulder.rotation.x = 0.9; arm.fore.rotation.x = 0.2; });
    paper.visible = walking;
  }

  function update_bubble(time) {
    if (picked === null || time > picked_until || zoom > 0.05) {
      bubble.style.display = 'none';
      return;
    }
    const head = new THREE.Vector3();
    bots[picked].head.getWorldPosition(head);
    head.y += 0.55;
    head.project(camera);
    bubble.textContent = tasks[picked];
    bubble.style.display = 'block';
    bubble.style.left = ((head.x + 1) / 2) * canvas.clientWidth + 'px';
    bubble.style.top = ((1 - head.y) / 2) * canvas.clientHeight + 'px';
  }

  let clock = 0;
  let previous = null;
  let frame = 0;

  function render(now) {
    const step = previous === null ? 0 : Math.min((now - previous) / 1000, 0.05);
    clock += step;
    // sekitar 1,4 detik untuk meluncur penuh
    zoom += Math.max(-step / 1.4, Math.min(step / 1.4, zoom_target - zoom));
    previous = now;
    const time = still ? 0 : clock;
    animate_bots(time);
    place_camera(time);
    if (frame % (state.running ? 3 : 9) === 0) {
      monitors.forEach((monitor) => monitor.redraw(time));
      // hasil tidak bergerak, cukup digambar sekali
      if (wall_dirty || !state.result || state.running) wall.redraw(time);
      wall_dirty = false;
    }
    frame++;
    renderer.render(scene, camera);
    update_bubble(clock);
  }

  function loop(now) {
    render(now);
    requestAnimationFrame(loop);
  }

  // saat pengguna mematikan animasi, adegan hanya digambar ulang ketika ada perubahan
  function redraw_once() {
    frame = 0;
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
    if (moved > 6 && zoom_target === 1) set_zoom(0);
    azimuth -= delta * 0.008;
    if (still) redraw_once();
  });
  canvas.addEventListener('pointerup', (event) => {
    drag = null;
    canvas.classList.remove('dragging');
    if (moved > 6) return;
    if (zoom_target === 1) {
      set_zoom(0);
      if (still) redraw_once();
      return;
    }
    const bounds = canvas.getBoundingClientRect();
    const pointer = new THREE.Vector2(
      ((event.clientX - bounds.left) / bounds.width) * 2 - 1,
      -((event.clientY - bounds.top) / bounds.height) * 2 + 1);
    const ray = new THREE.Raycaster();
    ray.setFromCamera(pointer, camera);
    if (state.result && !state.running && ray.intersectObject(wall.mesh)[0]) {
      set_zoom(1);
      if (still) redraw_once();
      return;
    }
    const hit = ray.intersectObjects(bots.map((bot) => bot.group), true)[0];
    if (!hit) return;
    let node = hit.object;
    while (node.userData.index === undefined) node = node.parent;
    picked = node.userData.index;
    picked_until = clock + (still ? 1e9 : 3);
    bots[picked].wave = clock + 1.6;
    if (still) redraw_once();
  });

  window.addEventListener('message', (event) => {
    if (event.origin !== window.location.origin || !event.data || event.data.type !== 'simulation') return;
    if (event.data.running === true && !state.running) state.started = still ? -3 : clock;
    state.running = event.data.running === true;
    state.progress = Math.max(0, Math.min(100, Number(event.data.progress) || 0));
    const raw = typeof event.data.result === 'string' ? event.data.result : '';
    if (raw !== state.raw) {
      state.raw = raw;
      state.result = null;
      try {
        const result = raw ? JSON.parse(raw) : null;
        if (result && result.metrics && result.fan) state.result = result;
      } catch (error) {
        state.result = null;
      }
      wall_dirty = true;
      set_zoom(state.result ? 1 : 0);
    } else if (state.running && zoom_target === 1) {
      set_zoom(0);
    }
    if (still) redraw_once();
  });

  window.addEventListener('resize', () => {
    resize();
    if (still) redraw_once();
  });

  // canvas 2D tidak menggambar ulang sendiri saat font selesai dimuat
  document.fonts.load('40px Inter').then(() => {
    wall_dirty = true;
    if (still) redraw_once();
  });

  resize();
  if (still) redraw_once(); else requestAnimationFrame(loop);
  // aplikasi baru memindahkan hasil ke layar ini setelah adegan terbukti jalan
  window.parent.postMessage({ type: 'office-ready' }, window.location.origin);
})();

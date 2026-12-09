// Adegan ilustrasi di halaman Simulator. Angka progres di layar dinding berasal dari aplikasi
// (postMessage); gerak bot hanya hiasan.
(function () {
  'use strict';

  const canvas = document.getElementById('scene');
  const hint = document.getElementById('hint');
  const nav = document.getElementById('nav');
  const desk = window.desk;
  const replay = window.result_screen;
  const still = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  const state = { running: false, progress: 0, started: 0, raw: '', result: null, error: '', form: false };
  let clock = 0;
  let bar_inset = 0;
  let market = [];
  let wall_dirty = true;
  // fase diakumulasi, bukan time * kecepatan, supaya ganti tempo tidak pernah melompat
  const motion = { cursor: 0, noise: 0, sway: 0, share: 0 };
  const spring_state = (value) => ({ value: value, velocity: 0 });
  const activity = spring_state(0);
  const sway_rate = spring_state(1);
  const mix = (a, b, k) => a + (b - a) * k;
  const between = (low, high) => low + Math.random() * (high - low);
  const clamp = (value, low, high) => Math.max(low, Math.min(high, value));
  const toward = (rate, step) => 1 - Math.exp(-rate * step);

  // pegas teredam kritis: halus saat mulai dan berhenti, tidak tergantung frame rate, boleh dibelokkan di tengah jalan
  function spring(item, target, omega, step) {
    if (still) {
      item.value = target;
      item.velocity = 0;
      return target;
    }
    const offset = item.value - target;
    const push = (item.velocity + omega * offset) * step;
    const decay = Math.exp(-omega * step);
    item.velocity = (item.velocity - omega * push) * decay;
    item.value = target + (offset + push) * decay;
    if (Math.abs(item.value - target) < 0.0005 && Math.abs(item.velocity) < 0.005) {
      item.value = target;
      item.velocity = 0;
    }
    return item.value;
  }
  const fail = () => window.office.send({ type: 'office-failed' });
  // layar HP: monitor dan layar dinding versi tegak. Dilihat dari lebar saja, karena keyboard mengubah tinggi
  const portrait = window.innerWidth < 600;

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
  renderer.localClippingEnabled = true;

  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x0e0e10);
  scene.fog = new THREE.Fog(0x0e0e10, 18, 34);
  const camera = new THREE.PerspectiveCamera(portrait ? 46 : 34, 1, 0.1, 100);

  scene.add(new THREE.HemisphereLight(0xcfc6f5, 0x14121c, 0.95));
  const sun = new THREE.DirectionalLight(0xffffff, 0.7);
  sun.position.set(5, 9, 6);
  sun.castShadow = true;
  sun.shadow.mapSize.set(1024, 1024);
  sun.shadow.camera.left = sun.shadow.camera.bottom = -9;
  sun.shadow.camera.right = sun.shadow.camera.top = 9;
  scene.add(sun);
  const glow = new THREE.PointLight(0x5e35b1, 0.9, 14);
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
    return {
      mesh: mesh,
      surface: surface,
      redraw: (time) => { draw(context, pixels_x, pixels_y, time); texture.needsUpdate = true; },
    };
  }

  // semua angka di monitor dihitung dari harga penutupan sebulan terakhir yang dikirim aplikasi
  const last = (stock) => stock.closes[stock.closes.length - 1];
  const move = (stock, days) => last(stock) / stock.closes[Math.max(0, stock.closes.length - 1 - days)] - 1;
  const signed = (value) => (value >= 0 ? '+' : '−') + Math.abs(value * 100).toFixed(1) + '%';
  const tone = (value) => (value >= 0 ? '#55C4A2' : '#E7556E');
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
        if (i === cursor % 7) { context.fillStyle = '#201540'; context.fillRect(6, y - 19, 388, 26); }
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
          context.fillStyle = 'rgba(94, 53, 177, ' + (0.12 + Math.max(0, value) * 0.85) + ')';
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
        context.fillStyle = (change >= 0 ? 'rgba(30, 86, 69, ' : 'rgba(124, 52, 64, ') +
          (0.55 + Math.min(1, Math.abs(change) * 18) * 0.45) + ')';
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

  function monitor_content(context, width, height, index) {
    context.fillStyle = '#15131d';
    context.fillRect(0, 0, width, height);
    if (!market.length) {
      words(context, 'Connecting to market data…', width / 2, height / 2, 18, '#ADADB8', 400, 'center');
      return;
    }
    const cursor = Math.floor(motion.cursor) + index;
    panels[index % panels.length](context, index * 7, cursor);
  }

  // layar dinding: progres asli selama berjalan, hasil setelah selesai
  // digambar di koordinat virtual tapi teksturnya 80%, supaya unggahan saat diputar tidak berat
  // layar tegak digantung cukup tinggi supaya kepala bot di meja belakang tidak menutupinya
  const board = portrait ? { width: 800, height: 1300, mesh_width: 3.4, mesh_height: 5.5, y: 3.95 }
    : { width: 1350, height: 1000, mesh_width: 6.2, mesh_height: 4.6, y: 3.5 };
  const wall = screen(board.mesh_width, board.mesh_height, board.width * 0.8, board.height * 0.8, (context, pixels_x, pixels_y, time) => {
    const width = board.width, height = board.height;
    context.setTransform(0.8, 0, 0, 0.8, 0, 0);
    context.fillStyle = '#131119';
    context.fillRect(0, 0, width, height);
    if (state.result && !state.running) {
      replay.draw(context, width, height, time, still, live.value);
      return;
    }
    const share = motion.share;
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
      for (let n = 1; n <= Math.ceil(40 * reach); n++) {
        // titik terakhir pecahan, supaya garis tumbuh tanpa meloncat per ruas
        const i = Math.min(n, 40 * reach);
        const spread = Math.sqrt(i / 40) * drift * height * 0.27;
        const noise = Math.sin(i * 0.9 + p * 7 + (state.running ? motion.noise : 0)) * 10;
        context.lineTo(56 + (i / 40) * (width - 112), origin + spread + noise);
      }
      context.strokeStyle = Math.abs(drift) < 0.12 ? '#EFEFF1' : 'rgba(157, 123, 234, 0.38)';
      context.lineWidth = Math.abs(drift) < 0.12 ? 6 : 3;
      context.stroke();
    }
  });
  wall.mesh.material.map.anisotropy = renderer.capabilities.getMaxAnisotropy();
  const frame_back = box(board.mesh_width + 0.35, board.mesh_height + 0.35, 0.16, metal, 0, board.y, -4.9);
  frame_back.receiveShadow = false;
  wall.mesh.position.set(0, board.y, -4.81);
  scene.add(wall.mesh);
  [-1, 1].forEach((side) => box(0.25, 1.1, 0.25, metal, side * (portrait ? 1.4 : 2.6), 0.55, -4.9));

  // isi lama layar dinding memudar di atas isi baru; cukup satu unggahan tekstur per pergantian
  const ghost = screen(board.mesh_width, board.mesh_height, wall.surface.width, wall.surface.height, (context) => {
    // digabung dengan sisa pudaran sebelumnya, persis seperti yang sedang terlihat
    context.globalAlpha = 1 - ghost.mesh.material.opacity;
    context.drawImage(wall.surface, 0, 0);
  });
  Object.assign(ghost.mesh.material, { transparent: true, depthWrite: false, opacity: 0 });
  ghost.mesh.material.map.anisotropy = wall.mesh.material.map.anisotropy;
  ghost.mesh.position.set(0, board.y, -4.808);
  ghost.mesh.visible = false;
  scene.add(ghost.mesh);
  let ghost_left = 0;

  function fade_wall() {
    if (still) return;
    ghost.redraw();
    ghost_left = 1;
    ghost.mesh.material.opacity = 1;
    ghost.mesh.visible = true;
  }

  const monitors = [];

  const trousers = material(0x23202c);
  const shoe = material(0x121016);
  const cloth = { white: material(0xe9e7f2), lilac: material(0xb9aee6), slate: material(0x7d8296), navy: material(0x2b3050), plum: material(0x3b2d57) };
  const tie_violet = material(0x5e35b1);
  const tie_dark = material(0x1f1b2e);

  function pivot(parent, x, y, z) {
    const group = new THREE.Group();
    group.position.set(x, y, z);
    parent.add(group);
    return group;
  }

  // ukuran rangka: paha, tinggi sumbu pinggang, lengan atas, lengan bawah sampai telapak
  const thigh = 0.34;
  const waist = 0.66;
  const upper_arm = 0.32;
  const fore_arm = 0.34;

  /** Robot berpakaian kantor. Hadap depan = sumbu -z. Kaki dan pinggang bersendi: bisa duduk, berdiri, berjalan. */
  function make_worker(look) {
    const group = new THREE.Group();
    const body = pivot(group, 0, 0, 0);
    const upper = pivot(body, 0, waist, 0);
    const eye = new THREE.MeshBasicMaterial({ color: look.accent });
    const top = look.jacket || look.shirt;
    const part = (width, height, depth, mat, x, y, z) => box(width, height, depth, mat, x, y - waist, z, upper);

    box(0.4, 0.14, 0.27, trousers, 0, 0.62, 0, body);
    const legs = [-0.11, 0.11].map((x) => {
      const hip = pivot(body, x, 0.6, 0);
      box(0.15, thigh + 0.07, 0.14, trousers, 0, -thigh / 2, 0, hip);
      const knee = pivot(hip, 0, -thigh, 0);
      box(0.13, 0.52, 0.13, trousers, 0, -0.28, 0, knee);
      box(0.15, 0.08, 0.26, shoe, 0, -0.55, -0.05, knee);
      return { hip: hip, knee: knee };
    });

    const torso = new THREE.Mesh(new THREE.CylinderGeometry(0.27, 0.2, 0.52, 24), top);
    torso.position.y = 0.94 - waist;
    torso.scale.z = 0.78;
    torso.castShadow = true;
    upper.add(torso);
    if (look.jacket) part(0.13, 0.4, 0.02, look.shirt, 0, 0.98, -0.2);
    part(0.36, 0.05, 0.2, shoe, 0, 0.69, 0);
    part(0.07, 0.07, 0.03, look.tie, 0, 1.15, -0.215);
    part(0.08, 0.3, 0.02, look.tie, 0, 0.97, -0.222);
    [-1, 1].forEach((side) => { part(0.1, 0.05, 0.05, look.shirt, side * 0.07, 1.19, -0.19).rotation.z = side * 0.5; });
    // kartu pegawai dengan tali
    part(0.012, 0.2, 0.01, tie_violet, 0.12, 1.07, -0.205).rotation.z = 0.12;
    part(0.1, 0.13, 0.012, cloth.white, 0.135, 0.92, -0.212);
    part(0.1, 0.03, 0.014, tie_violet, 0.135, 0.965, -0.213);

    const head = pivot(upper, 0, 1.44 - waist, 0);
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

    const arms = [-1, 1].map((side) => {
      const shoulder = pivot(upper, side * 0.31, 1.13 - waist, 0);
      box(0.11, upper_arm, 0.12, top, 0, -upper_arm / 2, 0, shoulder);
      const fore = pivot(shoulder, 0, -upper_arm, 0);
      box(0.1, 0.1, 0.3, top, 0, 0, -0.13, fore);
      box(0.105, 0.105, 0.03, look.shirt, 0, 0, -0.275, fore);
      box(0.08, 0.05, 0.1, shell, 0, 0, -fore_arm, fore);
      return { shoulder: shoulder, fore: fore, side: side };
    });
    return { group: group, body: body, upper: upper, head: head, eyes: eyes, arms: arms, legs: legs };
  }

  const aim = new THREE.Vector3(), elbow = new THREE.Vector3(), normal = new THREE.Vector3();
  const limb_a = new THREE.Vector3(), limb_b = new THREE.Vector3(), limb_c = new THREE.Vector3(-1, 0, 0);
  const world_basis = new THREE.Matrix4(), limb_basis = new THREE.Matrix4();

  /** Lengan dua ruas diarahkan ke sebuah titik (koordinat badan atas); siku condong ke arah pole. */
  function reach(arm, x, y, z, pole_x, pole_y, pole_z) {
    aim.set(x - arm.side * 0.31, y - (1.13 - waist), z);
    const distance = clamp(aim.length(), 0.12, upper_arm + fore_arm - 0.001);
    aim.normalize();
    const bend = Math.asin(clamp((upper_arm * upper_arm + fore_arm * fore_arm - distance * distance) / (2 * upper_arm * fore_arm), -1, 1));
    arm.fore.rotation.x = bend;
    limb_a.set(0, fore_arm * Math.sin(bend) - upper_arm, -fore_arm * Math.cos(bend)).normalize();
    limb_b.crossVectors(limb_c, limb_a);
    elbow.set(pole_x, pole_y, pole_z);
    elbow.addScaledVector(aim, -elbow.dot(aim)).normalize();
    normal.crossVectors(aim, elbow);
    world_basis.makeBasis(aim, elbow, normal);
    limb_basis.makeBasis(limb_a, limb_b, limb_c).transpose();
    arm.shoulder.quaternion.setFromRotationMatrix(world_basis.multiply(limb_basis));
  }

  /** 0 = duduk, 1 = berdiri. Telapak tetap di lantai; pinggul maju ke atas lutut. */
  function posture(bot, stand) {
    const angle = (1 - stand) * Math.PI / 2;
    bot.body.position.set(0, thigh * Math.cos(angle), thigh * Math.sin(angle));
    for (let i = 0; i < 2; i++) {
      bot.legs[i].hip.rotation.x = angle;
      bot.legs[i].knee.rotation.x = -angle;
    }
  }

  const tasks = [
    'Replaying real past days', 'Scaling to the volatility forecast', 'Counting losing scenarios',
    'Sorting for VaR 95%', 'Measuring drawdowns', 'Splitting risk by stock',
  ];
  const looks = [
    { accent: 0x9d7bea, shirt: cloth.white, jacket: cloth.navy, tie: tie_violet },
    { accent: 0x0ecb81, shirt: cloth.lilac, tie: tie_dark },
    { accent: 0x9d7bea, shirt: cloth.white, tie: tie_violet },
    { accent: 0xf6465d, shirt: cloth.white, jacket: cloth.plum, tie: tie_violet },
    { accent: 0x0ecb81, shirt: cloth.slate, tie: tie_dark },
    { accent: 0x9d7bea, shirt: cloth.white, jacket: cloth.slate, tie: tie_dark },
  ];
  const bots = [];

  // kursi bisa berputar dan digeser; sandarannya miring pada sumbu yang sama dengan pinggang bot
  function office_chair(parent) {
    const chair = pivot(parent, 0, 0, 0.07);
    box(0.46, 0.08, 0.44, shoe, 0, 0.49, -0.01, chair);
    const back = pivot(chair, 0, waist, 0.01);
    box(0.42, 0.5, 0.07, shoe, 0, 0.2, 0.26, back);
    cylinder(0.035, 0.4, metal, 0, 0.26, -0.01, chair);
    [0, 1, 2].forEach((i) => { box(0.52, 0.04, 0.06, metal, 0, 0.06, -0.01, chair).rotation.y = i * Math.PI / 3; });
    return { group: chair, back: back };
  }

  function table(parent, width, mug_x, mug_z, paper_x, paper_z) {
    box(width, 0.08, 0.9, wood, 0, 0.74, -0.58, parent);
    [-1, 1].forEach((side) => box(0.07, 0.74, 0.8, metal, side * (width / 2 - 0.08), 0.37, -0.58, parent));
    box(0.62, 0.03, 0.24, metal, 0, 0.8, -0.38, parent);
    box(0.09, 0.02, 0.13, metal, 0.48, 0.79, -0.36, parent);
    const mug = cylinder(0.055, 0.13, cloth.lilac, mug_x, 0.85, mug_z, parent);
    const paper = box(0.24, 0.02, 0.32, cloth.white, paper_x, 0.79, paper_z, parent);
    paper.rotation.y = 0.2;
    return { mug: mug, paper: paper };
  }

  /** Benda meja yang bisa diangkat; materialnya sendiri supaya bisa ikut memudar bersama pemegangnya. */
  function held_item(mesh) {
    mesh.material = mesh.material.clone();
    return { mesh: mesh, home: mesh.position.clone(), turn: mesh.rotation.y, held: false };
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
      // mug dan kertas diletakkan dalam jangkauan tangan
      const items = table(station, facing ? 2.3 : 2.1, -0.52, -0.28, 0.66, -0.32);
      const chair = office_chair(station);

      (facing ? [-0.66, 0.66] : [-0.5, 0.5]).forEach((x, side) => {
        const number = index * 2 + side;
        const display = screen(0.96, 0.6, 400, 250, (context, width, height) =>
          monitor_content(context, width, height, number));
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

      const bot = make_worker(looks[index]);
      station.add(bot.group);
      // material sendiri per bot, supaya satu bot bisa dipudarkan tanpa menyentuh yang lain
      const copies = new Map();
      bot.meshes = [];
      bot.group.traverse((part) => {
        if (!part.isMesh) return;
        if (!copies.has(part.material)) copies.set(part.material, part.material.clone());
        part.material = copies.get(part.material);
        bot.meshes.push(part);
      });
      bot.materials = Array.from(copies.values());
      bot.presence = spring_state(1);
      bot.index = index;
      bot.station = station;
      bot.chair = chair;
      bot.mug = held_item(items.mug);
      bot.paper = held_item(items.paper);
      wake(bot);
      bots.push(bot);
    });
  scene.updateMatrixWorld(true);

  // kurir yang mondar-mandir membawa laporan saat simulasi berjalan
  const runner = make_worker({ accent: 0xefeff1, shirt: cloth.white, jacket: cloth.navy, tie: tie_violet });
  box(0.34, 0.42, 0.03, cloth.white, 0, 0.92 - waist, -0.44, runner.upper);
  posture(runner, 1);
  runner.arms.forEach((arm) => reach(arm, arm.side * 0.19, 0.87 - waist, -0.42, arm.side, -0.6, 0.4));
  scene.add(runner.group);
  const home = { x: 1.9, z: 0.5, heading: Math.PI * 1.08 };
  const walker = { x: home.x, z: home.z, heading: home.heading, speed: 0, stride: 0, phase: 0, end: -1 };

  // meja pengguna: monitor besar yang menjadi tiket order
  const monitor_height = portrait ? 3.4 : 2.2;
  const monitor_width = portrait ? monitor_height * Math.max(0.52, Math.min(0.78, canvas.clientWidth / canvas.clientHeight * 1.12)) : 3.4;
  const monitor_center = new THREE.Vector3(0, 0.95 + monitor_height / 2, 4.2);
  const own_desk = new THREE.Group();
  own_desk.position.set(0, 0, 4.85);
  scene.add(own_desk);
  table(own_desk, 4.2, -1.85, -0.3, 1.8, -0.45);
  // monitor turun lewat celah di meja saat ditinggalkan, supaya tidak menutupi lantai.
  // Bagian di bawah permukaan meja dipotong bidang kliping, jadi tidak pernah menembus meja atau lantai.
  const slot_width = monitor_width + 0.16;
  const surface_y = 0.781;
  const above_desk = [new THREE.Plane(new THREE.Vector3(0, 1, 0), -surface_y)];
  const lift_metal = metal.clone();
  lift_metal.clippingPlanes = above_desk;
  lift_metal.clipShadows = true;
  const opening = new THREE.Mesh(new THREE.PlaneGeometry(slot_width, 0.145), new THREE.MeshBasicMaterial({ color: 0x07060a }));
  opening.rotation.x = -Math.PI / 2;
  opening.position.set(0, surface_y, -0.713);
  own_desk.add(opening);
  [-0.793, -0.633].forEach((z) => box(slot_width + 0.03, 0.012, 0.015, metal, 0, 0.786, z, own_desk));
  [-1, 1].forEach((side) => box(0.015, 0.012, 0.145, metal, side * slot_width / 2, 0.786, -0.713, own_desk));
  // rumah mekanisme lift di bawah meja
  box(slot_width + 0.04, 0.7, 0.16, metal, 0, 0.35, -0.7, own_desk);
  const lift = new THREE.Group();
  scene.add(lift);
  box(monitor_width + 0.12, monitor_height + 0.12, 0.08, lift_metal, 0, monitor_center.y, 4.15, lift);
  box(0.16, 0.3, 0.1, lift_metal, 0, 0.86, 4.12, lift);
  // cukup dalam supaya tepi atas monitor ikut tenggelam seluruhnya
  const travel = monitor_height + 0.26;
  const raised = spring_state(0);
  // layar kosong berwarna sama dengan isian: tiket HTML adalah satu-satunya gambar di monitor ini
  const own = new THREE.Mesh(new THREE.PlaneGeometry(monitor_width, monitor_height),
    new THREE.MeshBasicMaterial({ color: 0x0e0e10, clippingPlanes: above_desk }));
  own.position.copy(monitor_center);
  lift.add(own);
  lift.position.y = -travel;

  // kamera: meja (isi order), lantai (lihat tim bekerja), layar dinding (baca hasil)
  let azimuth = 0.36;
  // opens on the main screen: starting from the floor overview showed a few frames of it before the first status arrived
  let view = 'desk';
  let blend = 1;
  const from = { position: new THREE.Vector3(), target: new THREE.Vector3() };
  const shown = { position: new THREE.Vector3(), target: new THREE.Vector3() };
  const speed = { position: new THREE.Vector3(), target: new THREE.Vector3() };
  const from_speed = { position: new THREE.Vector3(), target: new THREE.Vector3() };
  const move_seconds = 1.4;
  const turned = spring_state(azimuth);
  const fog_far = spring_state(portrait ? 54 : 36);
  // denyut dan kilau layar hasil, pudar saat layar tidak sedang dibaca
  const live = spring_state(0);
  let replaying = false;
  let drag = null;
  let moved = 0;
  let desk_width = 0;
  let desk_height = 0;
  let watching = 0;
  let peek = 0;

  function pose(name) {
    const half = Math.tan(THREE.MathUtils.degToRad(camera.fov / 2));
    if (name === 'desk') {
      // kamera tegak lurus ke monitor, jadi isian tampil sebagai persegi yang tajam
      // di HP bagian bawah adegan tertutup bar: monitor harus muat di atasnya
      const covered = bar_inset / (canvas.clientHeight || 1);
      const distance = Math.max(monitor_height / (2 * half * (portrait ? 0.89 - covered : 0.76)),
        monitor_width / (2 * half * camera.aspect * (portrait ? 0.97 : 0.94)));
      const y = monitor_center.y + (portrait ? 0.09 - covered : 0.18) * half * distance;
      return { position: new THREE.Vector3(0, y, monitor_center.z + distance), target: new THREE.Vector3(0, y, monitor_center.z) };
    }
    if (name === 'wall') {
      // ruang tambahan di atas untuk tombol kamera
      const covered = bar_inset / (canvas.clientHeight || 1);
      const distance = Math.max((board.mesh_width / 2 + 0.1) / (half * camera.aspect),
        (board.mesh_height / 2 + 0.35) / (half * (1 - covered)));
      const y = board.y + 0.15 - covered * half * distance;
      return { position: new THREE.Vector3(0, y, -4.81 + distance), target: new THREE.Vector3(0, y, -4.81) };
    }
    if (name === 'station') {
      const station = stations[watching];
      station.updateMatrixWorld();
      // di layar tegak satu monitor saja yang muat; ketuk lagi untuk monitor sebelahnya
      const side = portrait ? (peek === 0 ? -0.5 : 0.5) * (Math.abs(station.rotation.y) > Math.PI / 2 ? 1.32 : 1) : 0;
      const distance = portrait ? 0.54 / (half * camera.aspect) : Math.max(1.12 / (half * camera.aspect), 0.52 / half);

      return {
        position: station.localToWorld(new THREE.Vector3(side, 1.5, -0.86 + distance)),
        target: station.localToWorld(new THREE.Vector3(side, 1.22, -0.86)),
      };
    }
    const distance = portrait ? 17 : camera.aspect < 1.15 ? 16 : 12.4;
    const angle = turned.value + (still ? 0 : Math.sin(motion.sway) * 0.07);
    return {
      position: new THREE.Vector3(Math.sin(angle) * distance, distance * 0.46, Math.cos(angle) * distance),
      target: new THREE.Vector3(0, 1.9, -0.8),
    };
  }

  function render_nav() {
    const items = [['desk', 'Your desk', state.form], ['floor', 'Floor', true], ['wall', 'Result', Boolean(state.result)]]
      .filter((item) => item[2]);
    nav.hidden = items.length < 2;
    if (view === 'wall' && !still) items.push(['replay', 'Replay', true]);
    const key = view + items.map((item) => item[0]).join();
    // tombol hanya dibangun ulang saat berubah, supaya fokus keyboard tidak hilang
    if (nav.dataset.key !== key) {
      nav.dataset.key = key;
      nav.replaceChildren(...items.map((item) => {
        const button = document.createElement('button');
        button.type = 'button';
        button.className = 'tab';
        button.textContent = item[1];
        if (item[0] !== 'replay') button.setAttribute('aria-pressed', item[0] === view);
        button.addEventListener('click', () => {
          if (item[0] !== 'replay') return go(item[0]);
          fade_wall();
          replay.replay();
          wall_dirty = true;
        });
        return button;
      }));
    }
    hint.textContent = view === 'floor' ? 'Drag to rotate · click a colleague to see their screens'
      : view === 'station' ? (state.running ? tasks[watching] : 'Closing prices, past month') : '';
  }

  /** Mulai gerak kamera baru dari posisi dan kecepatan sekarang, juga bila gerak sebelumnya belum selesai. */
  function retarget() {
    ['position', 'target'].forEach((key) => {
      from[key].copy(shown[key]);
      from_speed[key].copy(speed[key]).clampLength(0, 30);
    });
    blend = still ? 1 : 0;
  }

  function go(name) {
    if (name !== view) {
      retarget();
      // meninggalkan layar di tengah putaran tidak boleh menyisakan grafik setengah jadi: putarannya diteruskan
      if (view === 'wall' && state.result) {
        replaying = true;
        if (replay.point(null)) {
          fade_wall();
          wall_dirty = true;
        }
      }
      view = name;
      if (desk.root.contains(document.activeElement)) document.activeElement.blur();
    }
    render_nav();
    if (still) redraw_once();
  }

  // the first status picks the opening view; the camera starts there instead of flying down from the floor overview
  let opened = false;

  function jump_to_view() {
    const goal = pose(view);
    ['position', 'target'].forEach((key) => {
      shown[key].copy(goal[key]);
      from[key].copy(goal[key]);
      speed[key].set(0, 0, 0);
      from_speed[key].set(0, 0, 0);
    });
    blend = 1;
    show_scene();
    if (still) redraw_once();
  }

  // hidden until the first status has placed the camera, so no frame from a wrong pose is ever visible;
  // the timeout keeps the scene usable if the app never sends one
  function show_scene() {
    canvas.style.visibility = '';
  }

  const previous_shown = new THREE.Vector3();

  function place_camera(step) {
    const goal = pose(view);
    const t = blend, t3 = t * t * t;
    const eased = t3 * (10 - 15 * t + 6 * t * t);
    // basis Hermite untuk kecepatan awal: nol di ujung, jadi gerak yang dibelokkan tidak tersentak
    const carry = (t - t3 * (6 - 8 * t + 3 * t * t)) * move_seconds;
    ['position', 'target'].forEach((key) => {
      previous_shown.copy(shown[key]);
      shown[key].lerpVectors(from[key], goal[key], eased).addScaledVector(from_speed[key], carry);
      if (step > 0) speed[key].subVectors(shown[key], previous_shown).divideScalar(step);
    });
    camera.position.copy(shown.position);
    camera.lookAt(shown.target);
    camera.updateMatrixWorld();
    scene.fog.far = spring(fog_far, view === 'floor' && !portrait ? 36 : 54, 4, step);
  }

  // tempelkan elemen HTML ke empat sudut bidang monitor (homografi persegi -> segiempat)
  // tanpa pudar: tiket menempel utuh di monitor selama monitornya terlihat, ikut naik dan turun,
  // dan bagian yang sudah masuk celah meja dipotong
  function place_desk() {
    const open = state.form && view === 'desk';
    const up = raised.value > 0.001 && camera.position.z > monitor_center.z + 0.5;
    const sunk = clamp((surface_y - (monitor_center.y - monitor_height / 2 + lift.position.y)) / monitor_height, 0, 1);
    const visible = up && sunk < 1;
    desk.root.style.display = visible ? 'flex' : 'none';
    if (!visible) return;
    desk.root.style.clipPath = sunk > 0 ? 'inset(0 0 ' + (sunk * 100).toFixed(2) + '% 0)' : 'none';
    desk.root.style.pointerEvents = open && blend === 1 ? 'auto' : 'none';
    desk.root.inert = !open;
    const width = canvas.clientWidth, height = canvas.clientHeight;
    const [p0, p1, p2, p3] = [[-1, 1], [1, 1], [1, -1], [-1, -1]].map((corner) => {
      const point = new THREE.Vector3(corner[0] * monitor_width / 2, corner[1] * monitor_height / 2, 0.002)
        .add(monitor_center).add(lift.position).project(camera);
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
    desk.root.classList.toggle('narrow', desk_width < 520);
  }

  // benda yang sedang dipegang ikut memudar bersama pemiliknya
  function show_item(item, alpha) {
    const surface = item.mesh.material;
    surface.transparent = alpha < 1;
    surface.opacity = alpha;
    item.mesh.visible = alpha > 0.01;
  }

  function show_bot(bot, alpha) {
    show_item(bot.mug, bot.mug.held ? alpha : 1);
    show_item(bot.paper, bot.paper.held ? alpha : 1);
    if (bot.alpha === alpha) return;
    bot.alpha = alpha;
    bot.group.visible = alpha > 0.01;
    bot.materials.forEach((surface) => {
      surface.transparent = alpha < 1;
      surface.opacity = alpha;
    });
    bot.meshes.forEach((mesh) => { mesh.castShadow = alpha > 0.5; });
  }

  // ---- kegiatan di lantai: tiap bot punya kegiatan, waktu, dan acaknya sendiri ----
  function wake(bot) {
    const spot = (x) => [spring_state(x), spring_state(0.885 - waist), spring_state(-0.47)];
    bot.hand = [spot(-0.15), spot(0.15)];
    bot.want = { hand: [[0, 0, 0], [0, 0, 0]], desk: [true, true], yaw: 0, pitch: 0, lean: 0, swivel: 0, amp: 0, mouse: 0 };
    bot.yaw = spring_state(0);
    bot.pitch = spring_state(0);
    bot.lean = spring_state(0);
    bot.swivel = spring_state(0);
    bot.roll = spring_state(0);
    bot.stand = spring_state(0);
    bot.amp = spring_state(0);
    bot.raise = spring_state(0);
    bot.walk = { x: 0, z: 0, heading: 0, speed: 0, stride: 0, phase: 0 };
    bot.trip = null;
    bot.phase = between(0, 20);
    bot.blink = between(3.2, 5.4);
    bot.act = bot.index % 3 === 1 ? 'read' : 'type';
    bot.left = between(0.5, 7);
    bot.stage = 0;
    bot.burst = between(0, 2);
    bot.busy = true;
    bot.side = 1;
    bot.partner = null;
    bot.seed = between(0, 10);
  }

  const idle_weights = [['type', 26], ['read', 22], ['look', 13], ['swivel', 8], ['lean', 8], ['stretch', 5], ['sip', 10], ['paper', 8]];
  const work_weights = [['type', 68], ['read', 24], ['look', 8]];
  const durations = {
    type: [3, 9], read: [4, 10], look: [2.2, 5], swivel: [2.8, 6], lean: [3.5, 7], stretch: [2.8, 4.2], sip: [0.8, 2], paper: [3, 6],
  };

  /** Ada rekan yang sedang berjalan ke meja ini: jangan merentangkan tangan atau memutar kursi. */
  function expecting_guest(bot) {
    for (let i = 0; i < bots.length; i++) if (bots[i].trip && bots[i].trip.host === bot) return true;
    return false;
  }

  function begin(bot, act, seconds) {
    bot.act = act;
    bot.left = seconds === undefined ? between(durations[act][0], durations[act][1]) : seconds;
    bot.stage = 0;
    bot.side = Math.random() < 0.5 ? -1 : 1;
    bot.partner = null;
  }

  function choose(bot) {
    const list = state.running ? work_weights : idle_weights;
    let sum = 0;
    for (let i = 0; i < list.length; i++) if (list[i][0] !== bot.act) sum += list[i][1];
    let pick_at = Math.random() * sum;
    let act = 'type';
    for (let i = 0; i < list.length; i++) {
      if (list[i][0] === bot.act) continue;
      pick_at -= list[i][1];
      if (pick_at <= 0) {
        act = list[i][0];
        break;
      }
    }
    if ((act === 'stretch' || act === 'swivel' || act === 'lean') && expecting_guest(bot)) act = 'type';
    begin(bot, act);
    if (state.running) bot.left *= 0.6;
    if (act !== 'look') return;
    // menoleh ke rekan; kadang rekan itu menoleh balik dan mereka mengobrol sebentar
    const other = bots[(bot.index + 1 + Math.floor(Math.random() * (bots.length - 1))) % bots.length];
    bot.partner = other;
    if (!state.running && !other.trip && (other.act === 'type' || other.act === 'read') && Math.random() < 0.55) {
      begin(other, 'look', bot.left - between(0.2, 0.8));
      other.partner = bot;
    }
  }

  const scratch_a = new THREE.Vector3(), scratch_b = new THREE.Vector3();
  const wrap = (angle) => Math.atan2(Math.sin(angle), Math.cos(angle));
  const head_of = (bot, target) => bot.head.getWorldPosition(target);

  /** Sudut hadap (koordinat meja) dari tempat bot ke sebuah titik dunia. */
  function bearing(bot, point) {
    scratch_a.copy(point);
    bot.station.worldToLocal(scratch_a);
    const away = bot.trip !== null && bot.stand.value > 0.5;
    return Math.atan2(-(scratch_a.x - (away ? bot.walk.x : 0)), -(scratch_a.z - (away ? bot.walk.z : 0.08)));
  }

  // titik pegang dalam koordinat meja
  const mug_route = { grip: [-0.595, 0.85, -0.28], above: [-0.64, 0.99, -0.26], via: [-0.36, 1.12, -0.3], use: [-0.105, 1.34, -0.205] };
  const paper_route = { grip: [0.75, 0.842, -0.26], above: [0.75, 0.95, -0.26], via: [0.58, 1.02, -0.34], use: [0.3, 1.07, -0.38] };

  function wish(bot, i, x, y, z, desk_contact) {
    const target = bot.want.hand[i];
    target[0] = x;
    target[1] = y;
    target[2] = z;
    bot.want.desk[i] = desk_contact;
  }

  const keys = (bot, i) => wish(bot, i, i ? 0.15 : -0.15, 0.885, -0.47, true);
  const tuck = (bot, i) => wish(bot, i, i ? 0.22 : -0.22, 1.01, -0.2, false);
  const raise_arms = (bot) => {
    wish(bot, 0, -0.47, 1.68, 0.02, false);
    wish(bot, 1, 0.47, 1.68, 0.02, false);
  };
  // badan duduk berpusat di z = 0.08 dari meja
  const to_spot = (bot, i, spot) => wish(bot, i, spot[0], spot[1], spot[2] - 0.08, true);

  function near(bot, i, limit) {
    const target = bot.want.hand[i], hand = bot.hand[i];
    return Math.abs(hand[0].value - target[0]) < limit && Math.abs(hand[1].value + waist - target[1]) < limit &&
      Math.abs(hand[2].value - target[2]) < limit;
  }

  /** Raih, angkat, pakai, kembalikan. Tahap maju saat tangan benar-benar sampai, jadi benda tidak pernah meloncat. */
  function handle(bot, step) {
    const mug = bot.act === 'sip';
    const item = mug ? bot.mug : bot.paper;
    const route = mug ? mug_route : paper_route;
    const i = mug ? 0 : 1;
    keys(bot, 1 - i);
    // tegak: titik pegang dihitung tanpa kemiringan badan
    bot.want.lean = 0;
    if (state.running && bot.stage < 2 && !item.held) bot.stage = 6;
    if (state.running && bot.stage === 3) bot.left = Math.min(bot.left, 0.2);
    // lewat titik antara, supaya benda tidak menembus badan atau meja
    const outer = Math.abs(bot.hand[i][0].value) > Math.abs(route.via[0]) - 0.05;
    let spot = route.above;
    if (bot.stage === 1 || bot.stage === 5) spot = route.grip;
    else if (bot.stage === 2) spot = bot.hand[i][1].value + waist > route.above[1] - 0.03 || !outer ? route.via : route.above;
    else if (bot.stage === 3) spot = route.use;
    else if (bot.stage === 4) spot = outer ? route.above : route.via;
    to_spot(bot, i, spot);
    bot.want.pitch = bot.stage === 3 ? (mug ? 0.14 : -0.2) : -0.08;
    bot.want.yaw = bot.stage === 3 ? (mug ? 0 : -0.16) : (mug ? 0.4 : -0.4);

    if (bot.stage === 1) {
      if (near(bot, i, 0.006)) {
        item.held = true;
        bot.stage = 2;
      }
    } else if (bot.stage === 2) {
      if (spot === route.via && near(bot, i, 0.06)) bot.stage = 3;
    } else if (bot.stage === 3) {
      if (near(bot, i, 0.03)) bot.left -= step;
      if (bot.left <= 0) bot.stage = 4;
    } else if (bot.stage === 4) {
      if (spot === route.above && near(bot, i, 0.025)) bot.stage = 5;
    } else if (bot.stage === 5) {
      if (near(bot, i, 0.006)) {
        item.held = false;
        bot.stage = 6;
      }
    } else if (near(bot, i, 0.04)) {
      if (bot.stage === 6) choose(bot);
      else bot.stage = 1;
    }
  }

  function behave(bot, step, k) {
    const want = bot.want;
    const act = bot.act;
    want.yaw = want.swivel = want.amp = want.mouse = 0;
    want.pitch = -0.04 * k;
    want.lean = -0.06 * k;
    if (state.running && (act === 'swivel' || act === 'lean' || act === 'stretch' || (act === 'look' && bot.left > 1.4))) {
      bot.left = Math.min(bot.left, 0.2 + (bot.index % 3) * 0.25);
    }
    if (act === 'sip' || act === 'paper') {
      handle(bot, step);
      return;
    }
    const wave = Math.sin(bot.phase * mix(0.05, 0.12, k) + bot.seed);
    if (act === 'type') {
      // ledakan ketikan diselingi jeda; saat simulasi jedanya jauh lebih pendek
      bot.burst -= step;
      if (bot.burst <= 0) {
        bot.busy = !bot.busy;
        bot.burst = bot.busy ? between(0.8, 3.2) + 2 * k : between(0.4, 1.8) * (1 - 0.75 * k);
      }
      keys(bot, 0);
      keys(bot, 1);
      want.amp = bot.busy ? 1 : 0;
      want.yaw = wave * mix(0.16, 0.34, k);
      want.pitch = bot.busy ? -0.08 : 0.02;
    } else if (act === 'read') {
      keys(bot, 0);
      wish(bot, 1, 0.48, 0.865, -0.44, true);
      want.mouse = 1;
      want.yaw = bot.side * (Math.floor(bot.left / 2.6) % 2 ? 0.42 : -0.18);
      want.pitch = -0.1 + Math.sin(bot.left * mix(1.1, 2.4, k)) * 0.05;
    } else if (act === 'look') {
      tuck(bot, 0);
      keys(bot, 1);
      if (bot.partner) {
        head_of(bot.partner, scratch_b);
        want.yaw = clamp(wrap(bearing(bot, scratch_b) - bot.swivel.value), -1.15, 1.15);
        // saat saling menoleh, keduanya bergantian menggerakkan tangan
        if (bot.partner.partner === bot && Math.sin(clock * 1.7 + bot.index * 2.1) > 0.35) {
          wish(bot, 1, 0.38, 1.1 + Math.sin(clock * 6 + bot.seed) * 0.04, -0.3, false);
          want.pitch = Math.sin(clock * 4.3 + bot.seed) * 0.05;
        }
      }
    } else if (act === 'swivel') {
      tuck(bot, 0);
      tuck(bot, 1);
      want.swivel = bot.side * (0.45 + (bot.seed % 1) * 0.35);
      want.yaw = bot.side * 0.3;
    } else if (act === 'lean') {
      tuck(bot, 0);
      tuck(bot, 1);
      want.lean = 0.2;
      want.pitch = 0.1;
      want.yaw = wave * 0.4;
    } else {
      raise_arms(bot);
      want.lean = 0.18;
      want.pitch = 0.16;
    }
    bot.left -= step;
    if (bot.left <= 0) choose(bot);
  }

  // ---- berdiri dan berjalan ----
  /** Satu orang menuju satu titik: berbalik dulu baru melangkah. Mengembalikan sisa jaraknya. */
  function stroll(who, goal_x, goal_z, last_point, cruise, heading, step) {
    const dx = goal_x - who.x, dz = goal_z - who.z;
    const distance = Math.hypot(dx, dz);
    const arrived = last_point && distance < 0.12;
    const wanted = arrived ? heading : Math.atan2(-dx, -dz);
    const error = wrap(wanted - who.heading);
    const turn = clamp(error * toward(7, step), -4.5 * step, 4.5 * step);
    who.heading += turn;
    // tidak berjalan mundur atau menyamping
    const facing = Math.max(0, Math.cos(error));
    const top_speed = last_point ? Math.min(cruise, 0.15 + distance * 2.2) : cruise;
    const target_speed = arrived ? 0 : top_speed * facing * facing * facing;
    who.speed += clamp(target_speed - who.speed, -4 * step, 3 * step);
    who.x -= Math.sin(who.heading) * who.speed * step;
    who.z -= Math.cos(who.heading) * who.speed * step;
    if (arrived) {
      who.x += (goal_x - who.x) * toward(4, step);
      who.z += (goal_z - who.z) * toward(4, step);
    }
    const turning = step > 0 ? Math.abs(turn) / step : 0;
    who.stride += (Math.min(1, who.speed / 1.1 + turning * 0.12) - who.stride) * toward(8, step);
    who.phase += step * (who.speed * 6 + turning * 1.5);
    return arrived ? distance + Math.abs(error) * 0.1 : Math.max(distance, 0.12);
  }

  // titik jalan (koordinat dunia) dipilih supaya bebas dari meja, kursi, dan jalur kurir
  const left_lane = [[-3.02, 0.4], [-3.12, -0.4], [-3.23, -1.35]];
  // bot 0 keluar lewat sisi luar mejanya: celah antara kursinya dan meja sebelah terlalu sempit
  const to_front = [[-3.85, -0.75], [-3.0, 0.2], [-2.93, 0.98]];
  const to_back = left_lane.concat([[-3.28, -2.58]]);
  const to_wall = [[-3.0, -3.0], [-3.4, -4.1]];
  const mirror = (points) => points.map((point) => [-point[0], point[1]]);
  // exit: sisi meja (lokal) tempat bot keluar dari kursinya
  const routes = [
    { visit: { host: 3, exit: -1, points: to_front }, wall: { exit: 1, points: to_wall } },
    { visit: { host: 4, exit: -1, points: [[0.3, -3.36]] } },
    { visit: { host: 5, exit: 1, points: mirror(to_front) }, wall: { exit: -1, points: mirror(to_wall) } },
    { visit: { host: 0, exit: 1, points: to_back } },
    { visit: { host: 1, exit: 1, points: [[-0.3, -3.36]] } },
    { visit: { host: 2, exit: -1, points: mirror(to_back) } },
  ];
  const stand_spot = [0, 0.29];
  let trip_wait = between(3, 7);
  let last_walker = -1;

  function start_trip(bot, kind) {
    const route = routes[bot.index][kind];
    const path = [stand_spot];
    if (route) {
      path.push([route.exit * 0.86, 0.35]);
      route.points.forEach((point) => {
        const local = bot.station.worldToLocal(new THREE.Vector3(point[0], 0, point[1]));
        path.push([local.x, local.z]);
      });
    }
    bot.trip = { kind: kind, phase: 'tuck', path: path, at: 1, host: kind === 'visit' ? bots[route.host] : null,
      wait: kind === 'stretch' ? between(3, 5) : between(4.5, 8) };
    bot.partner = null;
    last_walker = bot.index;
    const host = bot.trip.host;
    if (host && (host.act === 'stretch' || host.act === 'swivel' || host.act === 'lean')) host.left = 0;
  }

  // hanya satu bot yang meninggalkan kursi pada satu waktu, jadi dua pejalan tidak pernah berpapasan
  function plan_trip(step) {
    if (state.running) return;
    for (let i = 0; i < bots.length; i++) if (bots[i].trip) return;
    trip_wait -= step;
    if (trip_wait > 0) return;
    const bot = bots[Math.floor(Math.random() * bots.length)];
    const free = bot.act === 'type' || bot.act === 'read' || bot.act === 'look';
    if (!free || bot.index === last_walker || (view === 'station' && bot.index === watching)) return;
    // meja belakang ada di depan layar dinding: selama ada hasil untuk dibaca, mereka tidak berdiri
    if ((bot.index === 1 || bot.index === 4) && state.result) return;
    const kinds = ['visit', 'visit', 'stretch'];
    if (routes[bot.index].wall) kinds.push('wall', 'wall');
    start_trip(bot, kinds[Math.floor(Math.random() * kinds.length)]);
  }

  function turn_back(trip, at) {
    trip.at = Math.max(0, at);
    trip.phase = trip.path.length > 1 ? 'back' : 'sit';
  }

  // sudah kembali di depan kursi dan menghadap meja: baru boleh duduk
  const settled = (bot) => Math.hypot(bot.walk.x - stand_spot[0], bot.walk.z - stand_spot[1]) < 0.04 &&
    Math.abs(wrap(bot.walk.heading)) < 0.05;

  /** Rapikan tangan, geser kursi, berdiri, jalan, berhenti sebentar, pulang, duduk. */
  function travel_bot(bot, step) {
    const trip = bot.trip, want = bot.want, who = bot.walk;
    const hurry = state.running;
    const cruise = hurry ? 1.8 : 0.85;
    want.yaw = want.pitch = want.lean = want.swivel = want.amp = want.mouse = 0;
    tuck(bot, 0);
    tuck(bot, 1);
    if (trip.phase === 'tuck') {
      if (Math.abs(bot.swivel.value) < 0.03 && Math.abs(bot.lean.value) < 0.03 && bot.hand[0][2].value > -0.24 &&
        bot.hand[1][2].value > -0.24) trip.phase = 'roll';
    } else if (trip.phase === 'roll') {
      if (bot.roll.value > 0.53) trip.phase = 'stand';
    } else if (trip.phase === 'stand') {
      if (bot.stand.value > 0.99) {
        who.x = stand_spot[0];
        who.z = stand_spot[1];
        who.heading = who.speed = who.stride = 0;
        trip.phase = trip.path.length > 1 ? 'out' : 'dwell';
      }
    } else if (trip.phase === 'out' || trip.phase === 'back') {
      const home_run = trip.phase === 'back';
      const goal = trip.path[trip.at];
      const final_point = home_run ? trip.at === 0 : trip.at === trip.path.length - 1;
      const left = stroll(who, goal[0], goal[1], final_point, cruise, home_run ? 0 : who.heading, step);
      if (!final_point && left < 0.18) trip.at += home_run ? -1 : 1;
      else if (final_point && (home_run ? settled(bot) : left < 0.13)) trip.phase = home_run ? 'sit' : 'dwell';
      // simulasi dimulai: balik lewat jalur yang sama
      if (hurry && trip.phase === 'out') turn_back(trip, trip.at - 1);
    } else if (trip.phase === 'dwell') {
      trip.wait -= step;
      stroll(who, who.x, who.z, true, cruise, dwell_heading(bot), step);
      if (trip.kind === 'stretch') {
        if (!hurry && trip.wait > 1) {
          raise_arms(bot);
          want.pitch = 0.15;
        }
      } else if (trip.kind === 'visit') {
        // tangan diturunkan sebelum berbalik, supaya tidak menyenggol monitor sebelah
        if (trip.wait > 0.8) visit(bot, trip);
      } else {
        want.pitch = 0.22;
        want.yaw = Math.sin(clock * 0.9 + bot.seed) * 0.28;
      }
      if (trip.wait <= 0 || hurry) turn_back(trip, trip.path.length - 2);
    } else {
      stroll(who, stand_spot[0], stand_spot[1], true, cruise, 0, step);
      if (bot.stand.value < 0.01 && bot.roll.value < 0.02) {
        bot.trip = null;
        begin(bot, 'type');
        trip_wait = between(5, 13);
      }
    }
  }

  function dwell_heading(bot) {
    const trip = bot.trip;
    if (trip.path.length < 2) return 0;
    if (trip.host) head_of(trip.host, scratch_b);
    else scratch_b.set(Math.sign(bot.station.position.x) * 1.8, 0, -4.8);
    return bearing(bot, scratch_b);
  }

  // dua bot mengobrol: yang didatangi memutar kursinya, keduanya bergantian bicara dengan tangan
  function visit(bot, trip) {
    const host = trip.host;
    if (Math.sin(clock * 1.5) > 0) {
      wish(bot, 1, 0.38, 1.1 + Math.sin(clock * 5.5) * 0.04, -0.28, false);
      bot.want.pitch = Math.sin(clock * 4) * 0.05;
    } else bot.want.pitch = -0.1;
    if (host.trip || host.act === 'sip' || host.act === 'paper' || host.act === 'chat') return;
    begin(host, 'chat', 0);
    host.partner = bot;
  }

  function host_chat(bot) {
    const want = bot.want;
    const guest = bot.partner;
    want.pitch = 0.08;
    want.lean = 0.03;
    want.amp = want.mouse = 0;
    tuck(bot, 0);
    tuck(bot, 1);
    head_of(guest, scratch_b);
    const turn = wrap(bearing(bot, scratch_b));
    want.swivel = clamp(turn, -1.0, 1.0);
    want.yaw = clamp(wrap(turn - bot.swivel.value), -1.1, 1.1);
    // tetap menghadap sampai tamunya menjauh, supaya tangan tidak kembali ke meja di depan tubuhnya
    const trip = guest.trip;
    if (trip !== null && trip.phase === 'dwell' && Math.sin(clock * 1.5) <= 0) {
      wish(bot, 0, -0.38, 1.1 + Math.sin(clock * 6) * 0.04, -0.28, false);
    }
    const leaving = trip !== null && trip.phase === 'back' && trip.at >= trip.path.length - 3;
    if (state.running || trip === null || (trip.phase !== 'dwell' && !leaving)) choose(bot);
  }

  /** Terapkan keinginan kegiatan lewat pegas, supaya pindah kegiatan tidak pernah menyentak. */
  function pose_bot(bot, step, k) {
    const want = bot.want, trip = bot.trip, who = bot.walk;
    const phase = trip ? trip.phase : '';
    const quick = 1 + 0.5 * k;
    const on_desk = Math.abs(bot.swivel.value) < 0.1 && bot.lean.value < 0.08 && !trip;
    // badan baru miring atau berputar setelah kedua tangan menjauhi meja
    const clear_of_desk = bot.hand[0][2].value > -0.25 && bot.hand[1][2].value > -0.25;
    const lean = clamp(spring(bot.lean, clear_of_desk ? want.lean : Math.min(want.lean, 0), 3.4 * quick, step), -0.1, 0.25);
    const swivel = spring(bot.swivel, clear_of_desk ? want.swivel : 0, 3.2 * quick, step);
    const sitting_down = phase === 'sit';
    const rolled = trip !== null && phase !== 'tuck' && !(sitting_down && bot.stand.value < 0.02);
    const standing = phase === 'stand' || phase === 'out' || phase === 'dwell' || phase === 'back';
    const roll = spring(bot.roll, rolled ? 0.55 : 0, 4 * quick, step);
    const stand = clamp(spring(bot.stand, standing ? 1 : 0, 4.2 * quick, step), 0, 1);

    bot.chair.group.rotation.y = trip ? 0 : swivel;
    bot.chair.group.position.z = 0.07 + roll + 0.25 * stand;
    bot.chair.back.rotation.x = lean;
    posture(bot, stand);
    if (phase === 'out' || phase === 'dwell' || phase === 'back' || sitting_down) {
      bot.group.position.set(who.x, Math.abs(Math.sin(who.phase)) * 0.025 * who.stride, who.z);
      bot.group.rotation.y = who.heading;
      for (let i = 0; i < 2; i++) {
        const swing = who.phase + i * Math.PI;
        bot.legs[i].hip.rotation.x += Math.sin(swing) * 0.42 * who.stride;
        bot.legs[i].knee.rotation.x -= Math.max(0, Math.sin(swing + 1.4)) * 0.6 * who.stride;
      }
      // geseran kursi tetap diikuti saat duduk kembali
      if (sitting_down) bot.group.position.z = 0.07 - 0.33 + roll;
    } else {
      // posisi duduk berputar mengelilingi tiang kursi
      bot.group.position.set(-0.33 * Math.sin(swivel), 0, 0.07 - 0.33 * Math.cos(swivel) + roll);
      bot.group.rotation.y = swivel;
    }
    bot.upper.rotation.x = lean;

    const amp = spring(bot.amp, want.amp, 12, step);
    const raised_arms = clamp(spring(bot.raise, want.hand[0][1] > 1.55 ? 1 : 0, 6, step), 0, 1);
    const cos = Math.cos(lean), sin = Math.sin(lean);
    for (let i = 0; i < 2; i++) {
      const arm = bot.arms[i], hand = bot.hand[i];
      let x = want.hand[i][0], y = want.hand[i][1], z = want.hand[i][2];
      let contact = want.desk[i];
      if (contact && !on_desk) {
        x = arm.side * 0.22;
        y = 1.01;
        z = -0.2;
        contact = false;
      }
      // tangan yang menyentuh meja tidak ikut miring bersama badan
      let up = y - waist, back = z;
      if (contact) {
        up = (y - waist) * cos + z * sin;
        back = z * cos - (y - waist) * sin;
      }
      // berjalan: lengan di sisi badan dan berayun
      if (stand > 0.6 && y < 1.05) {
        x = arm.side * 0.36;
        up = 0.53 - waist;
        back = -0.03 + Math.sin(who.phase + i * Math.PI) * 0.14 * who.stride;
      }
      // ayunan lebar (regang) dibuat lebih pelan
      const pace = quick * (1 - 0.35 * raised_arms);
      const hx = spring(hand[0], x, 7 * pace, step);
      // naik lebih cepat daripada maju, supaya tangan melewati tepi meja dari atas
      const hy = spring(hand[1], up, 9 * pace, step);
      const hz = spring(hand[2], back, 6.5 * pace, step);
      const tap = on_desk && contact ? amp : 0;
      const mouse = on_desk && i === 1 ? want.mouse : 0;
      const finger = Math.sin(bot.phase * (i ? 1.13 : 1) + i * 2.4);
      // tangan yang ditarik ke dada: siku diangkat supaya tidak menyapu keyboard saat kursi berputar
      const tucked = clamp((hz + 0.4) / 0.18, 0, 1) * clamp(hy / 0.2, 0, 1);
      reach(arm,
        hx + tap * Math.sin(bot.phase * 0.19 + i * 3) * 0.035 + mouse * Math.sin(bot.phase * 0.11) * 0.018,
        hy + tap * Math.max(0, finger) * mix(0.022, 0.032, k),
        hz + tap * Math.sin(bot.phase * 0.27 + i) * 0.018 + mouse * Math.sin(bot.phase * 0.07 + 1) * 0.015,
        arm.side * mix(0.75, 1, raised_arms), mix(mix(-0.35, -0.05, tucked), 0, raised_arms), mix(0.5, 0.25, raised_arms));
    }
    bot.head.rotation.y = spring(bot.yaw, want.yaw, 4.5 * quick, step);
    bot.head.rotation.x = spring(bot.pitch, want.pitch, 5, step);
    carry(bot, bot.mug, 0, lean);
    carry(bot, bot.paper, 1, lean);
  }

  function carry(bot, item, i, lean) {
    if (!item.held) {
      item.mesh.position.copy(item.home);
      item.mesh.rotation.set(0, item.turn, 0);
      return;
    }
    const hand = bot.hand[i];
    const y = hand[1].value * Math.cos(lean) - hand[2].value * Math.sin(lean) + waist;
    const z = hand[1].value * Math.sin(lean) + hand[2].value * Math.cos(lean) + 0.08;
    if (item === bot.mug) {
      item.mesh.position.set(hand[0].value + 0.075, y, z);
      return;
    }
    // kertas dipegang di tepinya dan makin tegak seiring terangkat
    const lifted = clamp((y - 0.88) / 0.18, 0, 1);
    item.mesh.position.set(hand[0].value - 0.09 - 0.02 * lifted, y - 0.052 * (1 - lifted) + 0.12 * lifted, z - 0.06 * (1 - lifted));
    item.mesh.rotation.set(1.25 * lifted * lifted, item.turn * (1 - lifted), 0);
  }

  const body_at = new THREE.Vector3(), view_local = new THREE.Vector3();

  // memudar halus bila menghalangi pandangan yang sedang dibaca
  function blocking(bot) {
    bot.body.getWorldPosition(body_at);
    const away = bot.trip !== null && bot.stand.value > 0.3;
    if (away && camera.position.y < 2.6 && Math.hypot(camera.position.x - body_at.x, camera.position.z - body_at.z) < 0.9) return true;
    if (view === 'wall') return away && body_at.z < -2.4 && Math.abs(body_at.x) < 3;
    if (view !== 'station' || blend <= 0.2) return false;
    if (bot.index === watching) return !away || Math.abs(bot.walk.x) < 1.5;
    view_local.copy(body_at);
    stations[watching].worldToLocal(view_local);
    return Math.abs(view_local.x) < 1.3 && view_local.z > -0.7 && view_local.z < 2.4;
  }

  function animate_bots(time, step) {
    const k = clamp(spring(activity, state.running ? 1 : 0, 3.5, step), 0, 1);
    if (!still) {
      motion.cursor += step * mix(0.8, 7, k);
      if (state.running) motion.noise += step * 4;
      plan_trip(step);
    }
    for (let index = 0; index < bots.length; index++) {
      const bot = bots[index];
      if (still) {
        keys(bot, 0);
        keys(bot, 1);
        bot.want.yaw = Math.sin(index * 2) * 0.22;
      } else {
        bot.phase += step * mix(12, 22, k);
        if (bot.trip) travel_bot(bot, step);
        else if (bot.act === 'chat') host_chat(bot);
        else behave(bot, step, k);
      }
      pose_bot(bot, step, k);
      const closing = (time + index * 0.9) % bot.blink;
      const blink = !still && closing < 0.18 ? 1 - 0.85 * Math.sin(closing / 0.18 * Math.PI) : 1;
      bot.eyes[0].scale.y = bot.eyes[1].scale.y = blink;
      show_bot(bot, clamp(spring(bot.presence, blocking(bot) ? 0 : 1, 9, step), 0, 1));
    }
    if (!still) walk_runner(step);
    runner.group.position.set(walker.x, Math.abs(Math.sin(walker.phase)) * 0.03 * walker.stride, walker.z);
    runner.group.rotation.y = walker.heading;
    for (let i = 0; i < 2; i++) {
      const swing = walker.phase + i * Math.PI;
      runner.legs[i].hip.rotation.x = Math.sin(swing) * 0.45 * walker.stride;
      runner.legs[i].knee.rotation.x = -Math.max(0, Math.sin(swing + 1.4)) * 0.6 * walker.stride;
    }
  }

  // mondar-mandir saat berjalan, lalu pulang dengan berjalan kaki ke tempatnya
  function walk_runner(step) {
    if (step <= 0) return;
    const goal_x = state.running ? walker.end * 2.25 : home.x;
    const goal_z = state.running ? -0.5 : home.z;
    if (state.running && Math.hypot(goal_x - walker.x, goal_z - walker.z) < 0.35) walker.end = -walker.end;
    stroll(walker, goal_x, goal_z, true, 1.6, home.heading, step);
  }

  let previous = null;
  let next_monitor = 0;
  let first_frame = true;
  let wall_mode = 'ready';
  let wall_wait = 0;
  let monitor_wait = 0;

  function paint_screens(time, step) {
    const mode = state.result && !state.running ? 'result' : state.running ? 'running' : 'ready';
    if (mode !== wall_mode) {
      wall_mode = mode;
      fade_wall();
      wall_dirty = true;
    }
    if (ghost_left > 0) {
      ghost_left = Math.max(0, ghost_left - step / 0.45);
      ghost.mesh.material.opacity = ghost_left * ghost_left * (3 - 2 * ghost_left);
      ghost.mesh.visible = ghost_left > 0;
    }
    // angka di layar naik halus selama 3 detik, tidak pernah mendahului progres asli
    const share = still ? state.progress / 100 : Math.max(0, Math.min(state.progress / 100, (clock - state.started) / 3));
    motion.share = still ? share : motion.share + (share - motion.share) * toward(8, step);

    const reading_result = mode === 'result' && view === 'wall' && blend === 1;
    const was_live = live.value;
    spring(live, reading_result ? 1 : 0, 9, step);
    let wall_moving = mode === 'running' || live.value !== 0 || was_live !== 0;
    if (mode === 'result' && !still) {
      if (reading_result) replaying = true;
      if (replaying && replay.advance(step)) wall_moving = true;
    }

    // paling banyak satu unggahan tekstur besar per frame supaya gerak tidak tersendat
    wall_wait += step;
    monitor_wait += step;
    let wall_painted = false;
    if (wall_dirty || (wall_moving && wall_wait > 0.03)) {
      wall.redraw(time);
      wall_dirty = false;
      wall_wait = 0;
      wall_painted = true;
    }
    if (first_frame || still) {
      monitors.forEach((monitor) => monitor.redraw(time));
      first_frame = false;
    } else if (monitor_wait > (wall_painted ? 0.1 : 0.03)) {
      monitors[next_monitor].redraw(time);
      next_monitor = (next_monitor + 1) % monitors.length;
      monitor_wait = 0;
    }
  }

  function render(now) {
    const step = previous === null ? 0 : clamp((now - previous) / 1000, 0, 0.05);
    previous = now;
    clock += step;
    blend = Math.min(1, blend + step / move_seconds);
    const time = still ? 0 : clock;
    motion.sway += step * 0.18 * spring(sway_rate, drag === null ? 1 : 0, 5, step);
    spring(turned, azimuth, 22, step);
    animate_bots(time, step);
    place_camera(step);
    // monitor baru naik setelah kamera lewat ke sisi depannya, supaya kamera tidak menembusnya
    const clear = still || camera.position.z > monitor_center.z + 0.6;
    const wanted = view !== 'desk' ? 0 : clear ? 1 : raised.value;
    spring(raised, wanted, 7, step);
    lift.position.y = -(1 - raised.value) * travel;
    paint_screens(time, step);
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

  function ray_from(event) {
    const bounds = canvas.getBoundingClientRect();
    const ray = new THREE.Raycaster();
    ray.setFromCamera(new THREE.Vector2(
      ((event.clientX - bounds.left) / bounds.width) * 2 - 1,
      -((event.clientY - bounds.top) / bounds.height) * 2 + 1), camera);
    return ray;
  }

  const reading = () => view === 'wall' && blend === 1 && state.result && !state.running;
  let scrubbing = false;

  function scrub(event) {
    const hit = ray_from(event).intersectObject(wall.mesh)[0];
    const changed = hit ? replay.point(hit.uv.x * board.width, (1 - hit.uv.y) * board.height) : replay.point(null);
    canvas.style.cursor = hit ? 'crosshair' : '';
    if (!changed) return;
    wall_dirty = true;
    if (still) redraw_once();
  }

  canvas.addEventListener('pointerleave', () => {
    if (!reading() || !replay.point(null)) return;
    wall_dirty = true;
    if (still) redraw_once();
  });

  canvas.addEventListener('keydown', (event) => {
    if (!reading()) return;
    const direction = { ArrowLeft: -1, ArrowRight: 1 }[event.key];
    if (direction) replay.step(direction);
    else if (event.key === 'Escape') replay.point(null);
    else return;
    event.preventDefault();
    wall_dirty = true;
    if (still) redraw_once();
  });

  canvas.addEventListener('pointerdown', (event) => {
    // menyentuh layar hasil berarti membaca, bukan memutar kamera
    if (reading() && ray_from(event).intersectObject(wall.mesh)[0]) {
      scrubbing = true;
      canvas.setPointerCapture(event.pointerId);
      scrub(event);
      return;
    }
    drag = event.clientX;
    moved = 0;
    canvas.classList.add('dragging');
    canvas.setPointerCapture(event.pointerId);
  });
  canvas.addEventListener('pointermove', (event) => {
    if (reading() && (drag === null || scrubbing)) return scrub(event);
    canvas.style.cursor = '';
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
    if (scrubbing) {
      scrubbing = false;
      return;
    }
    drag = null;
    canvas.classList.remove('dragging');
    if (moved > 6) return;
    if (view === 'wall') return go(state.form ? 'desk' : 'floor');
    if (view === 'station') {
      if (!portrait || peek === 1) return go('floor');
      retarget();
      peek = 1;
      if (still) redraw_once();
      return;
    }
    const ray = ray_from(event);
    if (state.result && !state.running && ray.intersectObject(wall.mesh)[0]) return go('wall');
    if (state.form && view === 'floor' && ray.intersectObject(own_desk, true)[0]) return go('desk');
    const hit = ray.intersectObjects(stations, true)[0];
    if (!hit) return;
    let node = hit.object;
    while (stations.indexOf(node) < 0) node = node.parent;
    watching = stations.indexOf(node);
    peek = 0;
    go('station');
  });

  canvas.addEventListener('pointercancel', () => {
    scrubbing = false;
    drag = null;
    canvas.classList.remove('dragging');
  });

  function on_status(data) {
    const was_running = state.running;
    const had_form = state.form;
    state.running = data.running === true;
    state.progress = Math.max(0, Math.min(100, Number(data.progress) || 0));
    state.form = data.form === true;
    const inset = Math.max(0, Number(data.inset) || 0);
    if (inset !== bar_inset) {
      bar_inset = inset;
      resize();
    }
    if (state.running && !was_running) {
      state.started = clock;
      motion.share = 0;
    }
    desk.set_status(state.running, typeof data.error === 'string' ? data.error : '');
    const raw = typeof data.result === 'string' ? data.result : '';
    let next = null;
    if (raw !== state.raw) {
      state.raw = raw;
      const result = window.office.parse(raw);
      state.result = result && result.metrics && result.fan ? result : null;
      if (state.result) {
        replay.load(state.result);
        replaying = false;
        if (still) replay.finish();
      }
      wall_dirty = true;
      if (state.result) next = 'wall';
    }
    if (state.running && !was_running) next = 'floor';
    else if (!state.running && was_running && !state.result) next = state.form ? 'desk' : 'floor';
    else if (!next && !state.running && state.form !== had_form) next = state.form ? 'desk' : 'floor';
    wall_dirty = true;
    if (!next && ((view === 'wall' && !state.result) || (view === 'desk' && !state.form))) next = 'floor';
    go(next || view);
    if (!opened) {
      opened = true;
      jump_to_view();
    }
  }

  window.office.on((data) => {
    if (data.type === 'simulation') on_status(data);
    if (data.type === 'desk') {
      const loaded = window.office.parse(data.data);
      if (loaded) desk.load(loaded);
    }
    if (data.type === 'market') {
      const list = window.office.parse(data.data);
      if (!Array.isArray(list) || !list.length) return;
      market = list;
      desk.set_market(list);
    }
    if (still) redraw_once();
  });

  window.addEventListener('desk-changed', () => {
    if (still) redraw_once();
  });

  window.addEventListener('resize', () => {
    // berpindah antara tegak dan lebar butuh adegan lain; aplikasi mengirim ulang isian dan hasil
    if ((window.innerWidth < 600) !== portrait) return window.location.reload();
    resize();
    if (still) redraw_once();
  });

  // canvas 2D tidak menggambar ulang sendiri saat font selesai dimuat
  document.fonts.load('40px Inter').then(() => {
    wall_dirty = true;
    if (still) redraw_once();
  });

  resize();
  const start = pose(view);
  shown.position.copy(start.position);
  shown.target.copy(start.target);
  from.position.copy(start.position);
  from.target.copy(start.target);
  render_nav();
  canvas.style.visibility = 'hidden';
  setTimeout(show_scene, 800);
  if (still) redraw_once(); else requestAnimationFrame(loop);
  // aplikasi baru memindahkan hasil ke layar ini setelah adegan terbukti jalan
  window.office.send({ type: 'office-ready' });
})();

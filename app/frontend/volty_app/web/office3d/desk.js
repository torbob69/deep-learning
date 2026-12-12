// Tiket order di layar utama. Hanya mengurus isian; progres dan hasil ada di monitor.js. Validasi akhir dan
// permintaan simulasi tetap di aplikasi (pesan 'office-draft' dan 'office-run').
(function () {
  'use strict';

  const root = document.getElementById('desk');
  const order = document.getElementById('order');
  const rows = document.getElementById('rows');
  const search = document.getElementById('search');
  const options = document.getElementById('options');
  const total_input = document.getElementById('total');
  const horizon_box = document.getElementById('horizons');
  const mode_box = document.getElementById('modes');
  const date_input = document.getElementById('start_date');
  const error_box = document.getElementById('error');
  const run_button = document.getElementById('run');
  const empty = document.getElementById('empty');
  const max_stocks = 10;

  let market = [];
  const draft = { holdings: [], horizon: 21, backtest: false, start_date: '' };
  let horizons = {};
  let matches = [];
  let active = 0;
  let busy = false;

  const by_ticker = (ticker) => market.find((stock) => stock.ticker === ticker);
  const amount_of = (holding) => {
    const value = Number(String(holding.usd).replace(/[$,\s]/g, ''));
    return Number.isFinite(value) && value > 0 ? value : 0;
  };
  const total = () => draft.holdings.reduce((sum, holding) => sum + amount_of(holding), 0);
  const dollars = (value) => '$' + value.toLocaleString('en-US', { maximumFractionDigits: 2, minimumFractionDigits: 2 });
  const change_of = (stock) => stock.closes[stock.closes.length - 1] / stock.closes[stock.closes.length - 2] - 1;
  const percent = (value) => (value >= 0 ? '↑ ' : '↓ ') + Math.abs(value * 100).toFixed(2) + '%';

  function node(tag, class_name, text) {
    const element = document.createElement(tag);
    if (class_name) element.className = class_name;
    if (text !== undefined) element.textContent = text;
    return element;
  }

  function logo(ticker) {
    const image = node('img', 'logo');
    image.alt = '';
    image.src = '../assets/assets/logos/' + encodeURIComponent(ticker) + '.png';
    image.onerror = () => { image.style.visibility = 'hidden'; };
    return image;
  }

  function changed() {
    error_box.textContent = '';
    window.dispatchEvent(new CustomEvent('desk-changed', { detail: draft }));
    window.office.send({ type: 'office-draft', data: JSON.stringify(draft) });
  }

  // porsi satu saham diubah, sisanya menyesuaikan sehingga total modal tetap
  function set_weight(index, weight) {
    const sum = total();
    if (draft.holdings.length < 2 || sum === 0) return;
    const wanted = Math.round(sum * Math.max(1, Math.min(99, weight)) / 100);
    const rest = sum - amount_of(draft.holdings[index]);
    draft.holdings.forEach((holding, i) => {
      if (i === index) holding.usd = String(wanted);
      else {
        const part = rest === 0 ? 1 / (draft.holdings.length - 1) : amount_of(holding) / rest;
        holding.usd = String(Math.max(1, Math.round((sum - wanted) * part)));
      }
    });
    // sisa pembulatan masuk ke porsi terbesar lainnya supaya total tidak bergeser
    const others = draft.holdings.filter((holding, i) => i !== index);
    const biggest = others.reduce((a, b) => (amount_of(b) > amount_of(a) ? b : a));
    biggest.usd = String(Math.max(1, Math.round(amount_of(biggest) + sum - total())));
    update_numbers();
    changed();
  }

  /** Angka turunan diperbarui tanpa membangun ulang baris, supaya kursor ketik tidak hilang. */
  function update_numbers() {
    const sum = total();
    if (document.activeElement !== total_input) total_input.value = Math.round(sum).toLocaleString('en-US');
    Array.from(rows.children).forEach((row, index) => {
      const holding = draft.holdings[index];
      const stock = by_ticker(holding.ticker);
      const amount = amount_of(holding);
      const input = row.querySelector('.amount input');
      if (document.activeElement !== input) input.value = holding.usd;
      const weight = sum === 0 ? 0 : Math.round(amount / sum * 100);
      const share = row.querySelector('.weight');
      share.textContent = weight + '%';
      share.setAttribute('aria-valuenow', weight);
      row.querySelector('.shares').textContent = stock && amount ? (amount / stock.closes[stock.closes.length - 1]).toFixed(2) : '–';
    });
    empty.hidden = draft.holdings.length > 0;
    search.disabled = busy || draft.holdings.length >= max_stocks;
    search.placeholder = draft.holdings.length >= max_stocks ? 'Ten stocks is the limit'
      : root.classList.contains('narrow') ? 'Add a stock' : 'Add a stock: ticker or company';
  }

  function holding_row(holding, index) {
    const stock = by_ticker(holding.ticker);
    const row = node('li', 'row');

    const name = node('div', 'name');
    name.append(logo(holding.ticker));
    const words = node('div');
    words.append(node('strong', '', holding.ticker), node('small', '', stock ? stock.name : ''));
    name.append(words);

    const last = node('div', 'last');
    if (stock) {
      const change = change_of(stock);
      last.append(node('span', '', dollars(stock.closes[stock.closes.length - 1])),
        node('small', change >= 0 ? 'up' : 'down', percent(change)));
    }

    const amount = node('div', 'amount');
    const input = node('input');
    input.type = 'text';
    input.inputMode = 'decimal';
    input.value = holding.usd;
    input.setAttribute('aria-label', holding.ticker + ' amount in USD');
    input.addEventListener('input', () => {
      holding.usd = input.value;
      update_numbers();
      changed();
    });
    const step = (direction) => {
      holding.usd = String(Math.max(100, Math.round(amount_of(holding) + direction * 500)));
      input.value = holding.usd;
      update_numbers();
      changed();
    };
    input.addEventListener('keydown', (event) => {
      if (event.key !== 'ArrowUp' && event.key !== 'ArrowDown') return;
      event.preventDefault();
      step(event.key === 'ArrowUp' ? 1 : -1);
    });
    [['−', -1, 'Less '], ['+', 1, 'More ']].forEach((item) => {
      const button = node('button', 'step', item[0]);
      button.type = 'button';
      button.setAttribute('aria-label', item[2] + holding.ticker + ' (500 USD)');
      button.addEventListener('click', () => step(item[1]));
      amount.append(button);
    });
    amount.insertBefore(input, amount.lastChild);

    const weight = node('div', 'weight');
    weight.tabIndex = 0;
    weight.setAttribute('role', 'slider');
    weight.setAttribute('aria-label', holding.ticker + ' share of capital');
    weight.setAttribute('aria-valuemin', '1');
    weight.setAttribute('aria-valuemax', '99');
    weight.title = 'Drag sideways to move capital';
    let from = null;
    weight.addEventListener('pointerdown', (event) => {
      from = { x: event.clientX, weight: amount_of(holding) / (total() || 1) * 100 };
      weight.setPointerCapture(event.pointerId);
    });
    weight.addEventListener('pointermove', (event) => {
      if (from) set_weight(index, from.weight + (event.clientX - from.x) / 3);
    });
    weight.addEventListener('pointerup', () => { from = null; });
    weight.addEventListener('pointercancel', () => { from = null; });
    weight.addEventListener('keydown', (event) => {
      const direction = { ArrowRight: 1, ArrowUp: 1, ArrowLeft: -1, ArrowDown: -1 }[event.key];
      if (!direction) return;
      event.preventDefault();
      set_weight(index, amount_of(holding) / (total() || 1) * 100 + direction);
    });

    const remove = node('button', 'remove', '×');
    remove.type = 'button';
    remove.setAttribute('aria-label', 'Remove ' + holding.ticker);
    remove.addEventListener('click', () => {
      draft.holdings.splice(index, 1);
      render_rows();
      changed();
      search.focus({ preventScroll: true });
    });

    row.append(name, last, amount, node('div', 'shares'), weight, remove);
    return row;
  }

  function render_rows() {
    rows.replaceChildren(...draft.holdings.map(holding_row));
    update_numbers();
  }

  function render_choices() {
    const tab = (label, selected, on_click) => {
      const button = node('button', 'tab', label);
      button.type = 'button';
      button.setAttribute('aria-pressed', selected);
      button.addEventListener('click', () => {
        on_click();
        render_choices();
        changed();
      });
      return button;
    };
    horizon_box.replaceChildren(...Object.keys(horizons).map((days) =>
      tab(horizons[days], Number(days) === draft.horizon, () => { draft.horizon = Number(days); })));
    mode_box.replaceChildren(
      tab('From today', !draft.backtest, () => { draft.backtest = false; }),
      tab('Backtest', draft.backtest, () => { draft.backtest = true; }));
    date_input.hidden = !draft.backtest;
    date_input.value = draft.start_date;
  }

  function close_options() {
    options.hidden = true;
    search.setAttribute('aria-expanded', 'false');
  }

  function add(stock) {
    if (!stock || draft.holdings.length >= max_stocks) return;
    draft.holdings.push({ ticker: stock.ticker, usd: '1000' });
    search.value = '';
    close_options();
    render_rows();
    changed();
    rows.lastChild.scrollIntoView({ block: 'nearest' });
  }

  function render_options() {
    const query = search.value.trim().toLowerCase();
    const held = new Set(draft.holdings.map((holding) => holding.ticker));
    const rank = (stock) => (stock.ticker.toLowerCase().startsWith(query) ? 0 : stock.name.toLowerCase().startsWith(query) ? 1 : 2);
    matches = market
      .filter((stock) => !held.has(stock.ticker))
      .filter((stock) => !query || stock.ticker.toLowerCase().startsWith(query) || stock.name.toLowerCase().includes(query))
      .sort((a, b) => (query ? rank(a) - rank(b) : 0))
      .slice(0, 6);
    active = Math.min(active, Math.max(0, matches.length - 1));
    options.replaceChildren(...matches.map((stock, index) => {
      const item = node('li');
      item.id = 'option_' + stock.ticker;
      item.setAttribute('role', 'option');
      item.setAttribute('aria-selected', index === active);
      const change = change_of(stock);
      item.append(logo(stock.ticker), node('strong', '', stock.ticker), node('span', '', stock.name),
        node('em', '', dollars(stock.closes[stock.closes.length - 1])), node('em', change >= 0 ? 'up' : 'down', percent(change)));
      // pointerdown, bukan click: daftar tidak boleh tertutup oleh blur lebih dulu
      item.addEventListener('pointerdown', (event) => {
        event.preventDefault();
        add(stock);
      });
      return item;
    }));
    if (!matches.length) options.append(node('li', 'none', 'No stock matches. Only the 50 covered stocks can be simulated.'));
    options.hidden = false;
    search.setAttribute('aria-expanded', 'true');
    search.setAttribute('aria-activedescendant', matches.length ? 'option_' + matches[active].ticker : '');
  }

  search.addEventListener('focus', render_options);
  search.addEventListener('click', render_options);
  search.addEventListener('blur', close_options);
  search.addEventListener('input', () => {
    active = 0;
    render_options();
  });
  search.addEventListener('keydown', (event) => {
    if (event.key === 'Escape') return close_options();
    if (event.key === 'Enter') {
      event.preventDefault();
      if (!options.hidden) add(matches[active]);
      return;
    }
    if (event.key !== 'ArrowDown' && event.key !== 'ArrowUp') return;
    event.preventDefault();
    if (options.hidden) return render_options();
    active = (active + (event.key === 'ArrowDown' ? 1 : -1) + matches.length) % (matches.length || 1);
    render_options();
  });

  total_input.addEventListener('change', () => {
    const wanted = amount_of({ usd: total_input.value });
    const sum = total();
    if (wanted && sum) {
      draft.holdings.forEach((holding) => { holding.usd = String(Math.max(1, Math.round(amount_of(holding) / sum * wanted))); });
      changed();
    }
    total_input.blur();
    update_numbers();
  });

  document.getElementById('equal').addEventListener('click', () => {
    const sum = total() || 1000 * draft.holdings.length;
    draft.holdings.forEach((holding) => { holding.usd = String(Math.round(sum / draft.holdings.length)); });
    update_numbers();
    changed();
  });

  date_input.addEventListener('change', () => {
    draft.start_date = date_input.value;
    changed();
  });

  run_button.addEventListener('click', () => {
    error_box.textContent = '';
    window.office.send({ type: 'office-run' });
  });

  const yesterday = new Date(Date.now() - 864e5);
  date_input.max = [yesterday.getFullYear(), yesterday.getMonth() + 1, yesterday.getDate()]
    .map((part) => String(part).padStart(2, '0')).join('-');

  window.desk = {
    root: root,
    draft: draft,
    load(data) {
      horizons = data.horizons || {};
      Object.assign(draft, data.draft);
      render_rows();
      render_choices();
      window.dispatchEvent(new CustomEvent('desk-changed', { detail: draft }));
    },
    set_market(list) {
      market = list;
      root.classList.remove('loading');
      render_rows();
    },
    set_status(running, error) {
      busy = running;
      order.querySelectorAll('input, button').forEach((control) => { control.disabled = running; });
      rows.inert = running;
      run_button.textContent = running ? 'The team is working…' : 'Run 5,000 scenarios';
      if (error !== error_box.textContent) error_box.textContent = error;
      update_numbers();
    },
  };
})();

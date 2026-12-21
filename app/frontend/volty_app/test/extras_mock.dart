/// Jawaban server palsu untuk endpoint tambahan; null kalau path-nya bukan salah satunya.
Object? respond_extras(String path) {
  if (path == '/paper/equity') {
    return {
      'initial_cash': 100000.0,
      'points': [
        {'day': '2026-07-15', 'equity': 100000.0},
        {'day': '2026-07-16', 'equity': 100020.0},
        {'day': '2026-07-17', 'equity': 100040.0},
      ],
    };
  }
  if (path == '/calendar/dividends') {
    return {
      'from': '2026-07-17',
      'to': '2026-08-16',
      'items': [
        {'ticker': 'NVDA', 'kind': 'dividend', 'ex_date': '2026-07-30', 'pay_date': '2026-08-03', 'amount': 0.04, 'special': false, 'new_rate': null, 'old_rate': null},
        {'ticker': 'AMD', 'kind': 'split', 'ex_date': '2026-08-05', 'pay_date': null, 'amount': null, 'special': false, 'new_rate': 4.0, 'old_rate': 1.0},
      ],
    };
  }
  if (path.endsWith('/dividends')) {
    return {
      'ticker': 'NVDA',
      'upcoming': [
        {'kind': 'dividend', 'ex_date': '2026-07-30', 'pay_date': '2026-08-03', 'amount': 0.04, 'special': false, 'new_rate': null, 'old_rate': null},
      ],
      'recent': [
        {'kind': 'dividend', 'ex_date': '2026-04-30', 'pay_date': '2026-05-03', 'amount': 0.04, 'special': false, 'new_rate': null, 'old_rate': null},
        {'kind': 'split', 'ex_date': '2026-01-05', 'pay_date': null, 'amount': null, 'special': false, 'new_rate': 10.0, 'old_rate': 1.0},
      ],
      'trailing_12m': 0.16,
      'yield_12m': 0.0015,
    };
  }
  if (path.endsWith('/quote')) {
    return {
      'ticker': 'NVDA',
      'source': 'IEX',
      'market_open': true,
      'quote': {
        'bid': 103.95, 'bid_size': 100, 'ask': 104.05, 'ask_size': 200, 'spread': 0.1, 'spread_pct': 0.00096,
        'ts': '2026-07-17T19:55:00+00:00', 'stale': false,
      },
    };
  }
  return null;
}

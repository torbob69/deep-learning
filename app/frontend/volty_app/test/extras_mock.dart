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
  if (path == '/calendar/events') {
    return {
      'from': '2026-07-17',
      'to': '2026-08-16',
      'events': [
        {'day': '2026-07-20', 'type': 'earnings', 'ticker': 'NVDA', 'name': 'NVIDIA Corp.', 'hour': 'amc', 'quarter': 2, 'year': 2026, 'eps_estimate': 1.25, 'revenue_estimate': 45000000000.0},
        {'day': '2026-07-30', 'type': 'dividend', 'ticker': 'NVDA', 'name': 'NVIDIA Corp.', 'pay_date': '2026-08-03', 'amount': 0.04, 'special': false, 'new_rate': null, 'old_rate': null},
        {'day': '2026-08-03', 'type': 'closed', 'label': 'Independence Day (observed)'},
        {'day': '2026-08-05', 'type': 'split', 'ticker': 'AMD', 'name': 'Advanced Micro Devices', 'pay_date': null, 'amount': null, 'special': false, 'new_rate': 4.0, 'old_rate': 1.0},
        {'day': '2026-08-06', 'type': 'early_close', 'label': '13:00'},
      ],
    };
  }
  if (path == '/paper/performance') {
    return {
      'trades': {
        'closed': 4, 'wins': 3, 'losses': 1, 'win_rate': 0.75, 'avg_win': 40.0, 'avg_loss': -20.0, 'profit_factor': 6.0,
        'best': {'day': '2026-07-15', 'ticker': 'NVDA', 'pnl': 60.0}, 'worst': {'day': '2026-07-16', 'ticker': 'AMD', 'pnl': -20.0},
      },
      'days': {
        'days': 3, 'best': {'day': '2026-07-16', 'change': 0.0002}, 'worst': {'day': '2026-07-17', 'change': 0.0001},
        'drawdown': {'depth': 0.0, 'peak_day': null, 'trough_day': null},
      },
      'by_ticker': [
        {'ticker': 'NVDA', 'realized': 100.0, 'closed': 3, 'wins': 3},
        {'ticker': 'AMD', 'realized': -20.0, 'closed': 1, 'wins': 0},
      ],
      'trade_count': 9,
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

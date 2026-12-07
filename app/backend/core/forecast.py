import math

DEFAULT_KAPPA = 1.37
MIN_TARGET_DAYS = 20


def fit_kappa(pairs, previous_kappa=DEFAULT_KAPPA):
    """pairs: (sigma_actual, q50) untuk hari target di 60 hari bursa terakhir."""
    if len(pairs) < MIN_TARGET_DAYS:
        return previous_kappa
    total = 0.0
    for sigma_actual, q50 in pairs:
        total += sigma_actual ** 2 / q50 ** 2
    return math.sqrt(total / len(pairs))


def kappa_for(day, fits):
    """fits: list (valid_from, kappa). Ambil baris terakhir dengan valid_from <= day."""
    chosen = DEFAULT_KAPPA
    chosen_from = None
    for valid_from, kappa in fits:
        if valid_from <= day and (chosen_from is None or valid_from > chosen_from):
            chosen, chosen_from = kappa, valid_from
    return chosen


def sigma_hat(q50, kappa):
    return kappa * q50


def shifted_sentiment(days, sentiment_by_day):
    """days: hari bursa berurutan, elemen terakhir = as_of_day (belum punya sigma).
    Baris hari t memakai S dari hari sentimen t+1; hari tanpa data = 0."""
    covariate = []
    for index in range(len(days) - 1):
        covariate.append(sentiment_by_day.get(days[index + 1], 0.0))
    return covariate


def is_first_trading_day_of_week(day, previous_day):
    return day.isocalendar()[:2] != previous_day.isocalendar()[:2]

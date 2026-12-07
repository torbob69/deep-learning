import math

Z = {0.80: 1.28, 0.95: 1.96}


def cumulative_sigma(sigmas):
    total = 0.0
    for sigma in sigmas:
        total += sigma ** 2
    return math.sqrt(total)


def price_range(p0, sigmas, level):
    spread = Z[level] * cumulative_sigma(sigmas)
    return p0 * math.exp(-spread), p0 * math.exp(spread)

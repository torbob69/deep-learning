import math
from decimal import ROUND_FLOOR, Decimal

K = {"conservative": 1.5, "moderate": 2.0, "aggressive": 2.5}
MIN_DISTANCE = 0.03
MAX_DISTANCE = 0.25


def stop_price(p0, sigma_5, k):
    distance = round(min(max(k * sigma_5, MIN_DISTANCE), MAX_DISTANCE), 4)
    raw = Decimal(str(p0)) * (1 - Decimal(str(distance)))
    return distance, float(raw.quantize(Decimal("0.01"), rounding=ROUND_FLOOR))


def stop_profiles(p0, sigmas_5):
    sigma_5 = math.sqrt(sum(s ** 2 for s in sigmas_5))
    profiles = []
    for name, k in K.items():
        distance, price = stop_price(p0, sigma_5, k)
        profiles.append({"profile": name, "k": k, "distance": distance, "stop_price": price})
    return profiles

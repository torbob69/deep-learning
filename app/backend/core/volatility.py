import math


def daily_sigma(prev_close, open_, high, low, close):
    overnight = math.log(open_ / prev_close) ** 2
    range_part = 0.5 * math.log(high / low) ** 2
    body = (2 * math.log(2) - 1) * math.log(close / open_) ** 2
    return math.sqrt(overnight + range_part - body)

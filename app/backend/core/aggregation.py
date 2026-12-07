BADGE_THRESHOLD = 0.15


def daily_summary(scores):
    total_conf = 0.0
    total_weighted = 0.0
    for s, c in scores:
        total_conf += c
        total_weighted += c * s
    if total_conf == 0:
        return 0.0, 0
    return total_weighted / total_conf, len(scores)


def badge(s, n):
    if n == 0:
        return "no_news"
    if s >= BADGE_THRESHOLD:
        label = "positive"
    elif s <= -BADGE_THRESHOLD:
        label = "negative"
    else:
        label = "neutral"
    return label


def sector_sentiment(stocks):
    total_n = 0
    total_weighted = 0.0
    for s, n in stocks:
        total_n += n
        total_weighted += n * s
    if total_n == 0:
        return None
    return total_weighted / total_n

import re
from datetime import timedelta


# perusahaan lain yang namanya memuat ticker kita
NOT_THIS_STOCK = {"NUE": re.compile(r"NUE Power", re.IGNORECASE)}


def normalize_title(title):
    text = title.lower()
    text = re.sub(r"\s[-|]\s[^-|]+$", "", text)
    text = re.sub(r"[^a-z0-9 ]", "", text)
    return text.strip()


def alias_regex(ticker, aliases):
    names = [ticker] + list(aliases)
    pattern = r"(?<![A-Za-z0-9])(" + "|".join(re.escape(n) for n in names) + r")(?![A-Za-z0-9])"
    flags = 0 if len(ticker) <= 2 else re.IGNORECASE
    return re.compile(pattern, flags)


def relevant_tickers(title, summary, regexes):
    text = title + " " + (summary or "")
    found = []
    for ticker, regex in regexes.items():
        searched = text
        if ticker in NOT_THIS_STOCK:
            searched = NOT_THIS_STOCK[ticker].sub("", text)
        if regex.search(searched):
            found.append(ticker)
    return found


def dedup_title(headlines, window_hours=48):
    ordered = sorted(headlines, key=lambda h: h["published_at"])
    last_seen = {}
    kept = []
    for item in ordered:
        norm = normalize_title(item["title"])
        previous = last_seen.get(norm)
        last_seen[norm] = item["published_at"]
        if previous is not None and item["published_at"] - previous < timedelta(hours=window_hours):
            continue
        kept.append(item)
    return kept

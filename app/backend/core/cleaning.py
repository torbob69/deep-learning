import re
from datetime import timedelta

import emoji


# perusahaan lain yang namanya memuat ticker kita
NOT_THIS_STOCK = {"NUE": re.compile(r"NUE Power", re.IGNORECASE)}


def emoji_to_text(emoji_char, emoji_info):
    if emoji_char in "©®™":
        return emoji_char
    name = emoji_info["en"].strip(":").replace("_", " ")
    return " " + name + " "


# harus sama persis dengan clean_text di experiment/main.ipynb, karena model dilatih pada teks hasil fungsi itu
def clean_text(text):
    text = re.sub(r"https?://\S+", "", text)
    text = re.sub(r"(?<!\w)@\w+", "@user", text)
    text = re.sub(r"\$[A-Za-z]{1,6}\b", "$ticker", text)
    text = re.sub(r" ([,.;:!?%)'])", r"\1", text)
    text = re.sub(r"\( ", "(", text)
    text = re.sub(r"(?<!\w)#(\w+)", r"\1", text)
    text = emoji.replace_emoji(text, replace=emoji_to_text)
    text = re.sub(r"\s+", " ", text)
    return text.strip()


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

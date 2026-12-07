import os
from pathlib import Path

from core.cleaning import clean_text

MAX_LENGTH = 64
BATCH_SIZE = 64
_state = {}


def model_version():
    return Path(os.environ["MODEL_DIR"]).name


def _load():
    if not _state:
        import torch
        from transformers import AutoModelForSequenceClassification, AutoTokenizer

        model_dir = os.environ["MODEL_DIR"]
        tokenizer = AutoTokenizer.from_pretrained(model_dir)
        device = "cuda" if torch.cuda.is_available() else "cpu"
        model = AutoModelForSequenceClassification.from_pretrained(model_dir).to(device).eval()
        # filled in one step so a failed load leaves _state empty and is retried on the next call
        _state.update(torch=torch, tokenizer=tokenizer, device=device, model=model)
    return _state


def score_texts(texts):
    state = _load()
    torch = state["torch"]
    id2label = state["model"].config.id2label
    cleaned = []
    for text in texts:
        cleaned.append(clean_text(text))
    results = []
    for start in range(0, len(texts), BATCH_SIZE):
        batch = state["tokenizer"](cleaned[start:start + BATCH_SIZE], truncation=True,
                                   max_length=MAX_LENGTH, padding=True, return_tensors="pt").to(state["device"])
        with torch.no_grad():
            probs = state["model"](**batch).logits.softmax(-1).cpu().tolist()
        for row in probs:
            by_label = {id2label[i].lower(): p for i, p in enumerate(row)}
            best = max(by_label, key=by_label.get)
            results.append({"p_neg": by_label["negative"], "p_neu": by_label["neutral"],
                            "p_pos": by_label["positive"],
                            "score": by_label["positive"] - by_label["negative"],
                            "label": best, "confidence": by_label[best]})
    return results

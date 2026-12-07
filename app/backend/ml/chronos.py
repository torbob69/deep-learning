import math
import os

import pandas as pd

CONFIG = "chronos2+s"
HORIZON = 21
QUANTILES = [0.1, 0.5, 0.9]
_state = {}


def _pipeline():
    if "pipe" not in _state:
        import torch
        from chronos import Chronos2Pipeline

        device = "cuda" if torch.cuda.is_available() else "cpu"
        revision = os.environ.get("CHRONOS_REVISION") or None
        _state["pipe"] = Chronos2Pipeline.from_pretrained("amazon/chronos-2", revision=revision,
                                                          device_map=device)
    return _state["pipe"]


def predict(context):
    """context: DataFrame item_id, timestamp, target (ln sigma), S. Return DataFrame item_id, h, q10, q50, q90 (sigma)."""
    forecast = _pipeline().predict_df(context, prediction_length=HORIZON, quantile_levels=QUANTILES,
                                      target="target")
    forecast["h"] = forecast.groupby("item_id").cumcount() + 1
    result = pd.DataFrame({"item_id": forecast["item_id"], "h": forecast["h"]})
    for level, name in zip(["0.1", "0.5", "0.9"], ["q10", "q50", "q90"]):
        result[name] = forecast[level].apply(math.exp)
    return result

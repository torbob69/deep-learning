def trade_stats(closed):
    """Win rate and averages over the sells; closed is a list of (day, ticker, realized_pnl)."""
    wins = [trade for trade in closed if trade[2] > 0]
    losses = [trade for trade in closed if trade[2] < 0]
    gross_win = sum(trade[2] for trade in wins)
    gross_loss = -sum(trade[2] for trade in losses)
    return {
        "closed": len(closed), "wins": len(wins), "losses": len(losses),
        "win_rate": len(wins) / len(closed) if closed else None,
        "avg_win": gross_win / len(wins) if wins else None,
        "avg_loss": -gross_loss / len(losses) if losses else None,
        "profit_factor": gross_win / gross_loss if gross_loss else None,
        "best": max(closed, key=lambda trade: trade[2]) if closed else None,
        "worst": min(closed, key=lambda trade: trade[2]) if closed else None,
    }


def day_stats(points):
    """Best and worst day and the deepest fall from a peak; points is a list of (day, equity)."""
    changes = [(day, equity / before - 1) for (_, before), (day, equity) in zip(points, points[1:]) if before]
    drawdown = {"depth": 0.0, "peak_day": None, "trough_day": None}
    if points:
        peak_day, peak = points[0]
        for day, equity in points:
            if equity > peak:
                peak_day, peak = day, equity
            if peak and (peak - equity) / peak > drawdown["depth"]:
                drawdown = {"depth": (peak - equity) / peak, "peak_day": peak_day, "trough_day": day}
    return {"days": len(points), "best": max(changes, key=lambda change: change[1]) if changes else None,
            "worst": min(changes, key=lambda change: change[1]) if changes else None, "drawdown": drawdown}

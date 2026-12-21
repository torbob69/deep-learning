import time
from collections import deque
from threading import Lock

from fastapi import HTTPException

MAX_KEYS = 10000


class SlidingWindow:
    """In-process only: state is lost on restart and not shared between uvicorn workers,
    so with N workers the real ceiling is N x max_calls. Fine for a single-container laptop deploy."""

    def __init__(self, max_calls, window_seconds):
        self.max_calls = max_calls
        self.window_seconds = window_seconds
        self.calls = {}
        self.lock = Lock()

    def check(self, key):
        now = time.monotonic()
        with self.lock:
            if len(self.calls) >= MAX_KEYS:
                self._purge(now)
            if key not in self.calls and len(self.calls) >= MAX_KEYS:
                raise HTTPException(status_code=429, detail="terlalu banyak permintaan, coba lagi nanti",
                                    headers={"Retry-After": str(self.window_seconds)})
            queue = self.calls.setdefault(key, deque())
            while queue and now - queue[0] >= self.window_seconds:
                queue.popleft()
            if len(queue) >= self.max_calls:
                retry_after = int(self.window_seconds - (now - queue[0])) + 1
                raise HTTPException(status_code=429, detail="terlalu banyak permintaan, coba lagi nanti",
                                    headers={"Retry-After": str(retry_after)})
            queue.append(now)

    def _purge(self, now):
        for key in list(self.calls):
            queue = self.calls[key]
            while queue and now - queue[0] >= self.window_seconds:
                queue.popleft()
            if not queue:
                del self.calls[key]

    def reset(self):
        with self.lock:
            self.calls.clear()


# global limiters stop a caller from dodging the per-client limit by inventing client_ids
headline_client = SlidingWindow(20, 60)
headline_global = SlidingWindow(120, 60)
feedback_client = SlidingWindow(30, 60)
feedback_global = SlidingWindow(300, 60)
simulation_client = SlidingWindow(5, 60)
simulation_global = SlidingWindow(10, 60)
stoploss_global = SlidingWindow(120, 60)
live_global = SlidingWindow(300, 60)
intraday_global = SlidingWindow(300, 60)
calendar_global = SlidingWindow(300, 60)
browse_global = SlidingWindow(300, 60)
paper_read_client = SlidingWindow(120, 60)
paper_write_client = SlidingWindow(30, 60)
paper_global = SlidingWindow(600, 60)
auth_client = SlidingWindow(10, 60)
auth_global = SlidingWindow(600, 60)
auth_user = SlidingWindow(60, 60)

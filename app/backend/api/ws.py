import asyncio
import json
import logging
import os
import re
import threading
import time
from collections import deque
from uuid import UUID

import psycopg
from fastapi import APIRouter, WebSocket

from api import queries
from db.session import engine, listen_dsn

router = APIRouter()
logger = logging.getLogger("volty.api")

# uvicorn buffers a whole frame before the app sees it, so --ws-max-size must be set as well
MAX_MESSAGE_BYTES = 2048
MAX_CONNECTIONS = 100
MAX_LIFETIME_SECONDS = 1800  # koneksi yang diam tetap menahan slot, jadi dibatasi umurnya
MAX_TOPICS = 20
MAX_MESSAGES_PER_MINUTE = 10
MAX_REPLAY = 500
QUEUE_SIZE = 200
PING_SECONDS = 30
SUBSCRIBE_SECONDS = 10
SEND_SECONDS = 10
TOPIC_TYPES = {"news": "news.updated", "forecast": "forecast.updated", "price": "price.updated"}
# price bars are never replayed: a client fills gaps with GET /stocks/{ticker}/intraday
REPLAY_TYPES = {topic: event_type for topic, event_type in TOPIC_TYPES.items() if topic != "price"}


ACCOUNT_TOKEN = re.compile(r"^[0-9a-f]{32}$")


def topic_of(event):
    if event["type"] == "account.updated":
        return "account:" + str(event["data"].get("account"))
    if event["type"].startswith("sim."):
        return "sim:" + str(event["data"].get("job_id"))
    for topic, event_type in TOPIC_TYPES.items():
        if event["type"] == event_type:
            return topic
    return None


class Subscriber:
    def __init__(self):
        self.topics = set()
        self.queue = asyncio.Queue(QUEUE_SIZE)
        self.loop = asyncio.get_running_loop()
        self.overflow = False
        self.send_lock = asyncio.Lock()
        self.replayed = set()

    def push(self, event):
        try:
            self.queue.put_nowait(event)
        except asyncio.QueueFull:
            self.overflow = True


class Hub:
    def __init__(self):
        self.subscribers = set()
        self.lock = threading.Lock()
        self.thread = None
        self.ready = threading.Event()

    def add(self, subscriber):
        with self.lock:
            if len(self.subscribers) >= MAX_CONNECTIONS:
                return False
            self.subscribers.add(subscriber)
            return True

    def remove(self, subscriber):
        with self.lock:
            self.subscribers.discard(subscriber)

    def publish(self, event):
        topic = topic_of(event)
        with self.lock:
            subscribers = list(self.subscribers)
        for subscriber in subscribers:
            if topic in subscriber.topics:
                try:
                    subscriber.loop.call_soon_threadsafe(subscriber.push, event)
                except RuntimeError:
                    self.remove(subscriber)

    def start(self):
        with self.lock:
            if self.thread is None:
                self.thread = threading.Thread(target=self.listen_forever, name="listen_events", daemon=True)
                self.thread.start()

    def listen_forever(self):
        last_id = None
        while True:
            try:
                with psycopg.connect(listen_dsn(), autocommit=True) as listener:
                    listener.execute("listen events")
                    with engine.connect() as conn:
                        if last_id is None:
                            last_id = queries.last_event_id(conn)
                        else:
                            types = list(REPLAY_TYPES.values()) + ["sim.progress", "sim.done"]
                            for event in queries.events_since(conn, last_id, types, [], MAX_REPLAY):
                                self.publish(event)
                                last_id = max(last_id, event["id"])
                    self.ready.set()
                    for notification in listener.notifies():
                        with engine.connect() as conn:
                            event = queries.event_by_id(conn, int(notification.payload))
                        if event is not None:
                            self.publish(event)
                            last_id = max(last_id, event["id"])
            except Exception:
                logger.exception("event listener failed, reconnecting")
                self.ready.clear()
                time.sleep(2)


hub = Hub()


def allowed_origins():
    origins = []
    for origin in os.environ.get("CORS_ORIGINS", "").split(","):
        if origin.strip():
            origins.append(origin.strip())
    return origins


def parse_subscribe(message):
    """Return (topics, last_event_id), atau None kalau pesan tidak valid."""
    try:
        body = json.loads(message)
        if body["action"] != "subscribe":
            return None
        names = body["topics"]
        if not isinstance(names, list) or not 1 <= len(names) <= MAX_TOPICS:
            return None
        topics = set()
        for name in names:
            if name in TOPIC_TYPES:
                topics.add(name)
            elif name.startswith("sim:"):
                topics.add("sim:" + str(UUID(name[4:])))
            elif name.startswith("account:") and ACCOUNT_TOKEN.fullmatch(name[8:]):
                topics.add(name)
            else:
                return None
        last_event_id = body.get("last_event_id")
        if last_event_id is not None:
            if type(last_event_id) is not int or not 0 <= last_event_id < 2**63:
                return None
    except (ValueError, KeyError, TypeError, AttributeError, RecursionError):
        return None
    return topics, last_event_id


def load_replay(topics, last_event_id):
    """Event sim:{job_id} selalu diulang, karena job bisa selesai sebelum client sempat berlangganan."""
    types = []
    job_ids = []
    for topic in topics:
        if topic.startswith("sim:"):
            job_ids.append(topic[4:])
        elif last_event_id is not None and topic in REPLAY_TYPES:
            types.append(REPLAY_TYPES[topic])
    if not types and not job_ids:
        return []
    with engine.connect() as conn:
        return queries.events_since(conn, last_event_id or 0, types, job_ids, MAX_REPLAY)


async def send(websocket, message):
    await asyncio.wait_for(websocket.send_json(message), SEND_SECONDS)


async def read_loop(websocket, subscriber):
    recent = deque()
    while True:
        if subscriber.topics:
            message = await websocket.receive()
        else:
            try:
                message = await asyncio.wait_for(websocket.receive(), SUBSCRIBE_SECONDS)
            except TimeoutError:
                return 1008
        if message["type"] == "websocket.disconnect":
            return None
        data = message.get("text")
        if data is None:
            return 1003
        if len(data.encode()) > MAX_MESSAGE_BYTES:
            return 1009
        now = time.monotonic()
        while recent and now - recent[0] >= 60:
            recent.popleft()
        if len(recent) >= MAX_MESSAGES_PER_MINUTE:
            return 1008
        recent.append(now)
        request = parse_subscribe(data)
        if request is None:
            return 1008
        topics, last_event_id = request
        async with subscriber.send_lock:
            # topics first, so nothing published during the replay query is lost
            subscriber.topics = topics
            await asyncio.to_thread(hub.ready.wait, 5)
            events = await asyncio.to_thread(load_replay, topics, last_event_id)
            replayed = set()
            for event in events:
                await send(websocket, event)
                replayed.add(event["id"])
            subscriber.replayed = replayed


async def write_loop(websocket, subscriber):
    while True:
        try:
            event = await asyncio.wait_for(subscriber.queue.get(), PING_SECONDS)
        except TimeoutError:
            event = None
        if subscriber.overflow:
            return 1013
        async with subscriber.send_lock:
            if event is None:
                await send(websocket, {"type": "ping"})
            elif event["id"] not in subscriber.replayed:
                await send(websocket, event)


@router.websocket("/ws")
async def websocket_endpoint(websocket: WebSocket):
    origin = websocket.headers.get("origin")
    if origin is not None and origin not in allowed_origins():
        await websocket.close(code=1008)
        return
    subscriber = Subscriber()
    if not hub.add(subscriber):
        await websocket.close(code=1013)
        return
    tasks = []
    try:
        await websocket.accept()
        hub.start()
        tasks = [asyncio.create_task(read_loop(websocket, subscriber)),
                 asyncio.create_task(write_loop(websocket, subscriber))]
        done, _ = await asyncio.wait(tasks, timeout=MAX_LIFETIME_SECONDS, return_when=asyncio.FIRST_COMPLETED)
        if not done:
            code = 1000
        else:
            try:
                code = done.pop().result()
            except Exception:
                logger.exception("websocket connection failed")
                code = 1011
        if code is not None:
            try:
                await websocket.close(code=code)
            except Exception:
                logger.info("websocket already closed")
    finally:
        hub.remove(subscriber)
        for task in tasks:
            task.cancel()

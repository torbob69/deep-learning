from fastapi.responses import JSONResponse


class LimitBodySize:
    """Counts the bytes actually received: a chunked request has no Content-Length to check."""

    def __init__(self, app, max_bytes):
        self.app = app
        self.max_bytes = max_bytes

    async def __call__(self, scope, receive, send):
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return
        messages = []
        size = 0
        while True:
            message = await receive()
            messages.append(message)
            size += len(message.get("body", b""))
            if size > self.max_bytes:
                response = JSONResponse(status_code=413, content={"detail": "body terlalu besar"})
                await response(scope, receive, send)
                return
            if not message.get("more_body"):
                break

        async def replay():
            if messages:
                return messages.pop(0)
            return await receive()

        await self.app(scope, replay, send)

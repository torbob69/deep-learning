FROM python:3.12-slim AS builder
WORKDIR /build
COPY requirements.txt requirements-vps.txt ./
# server tanpa GPU memakai REQUIREMENTS=requirements-vps.txt (torch CPU, tanpa CUDA)
ARG REQUIREMENTS=requirements.txt
RUN pip install --no-cache-dir --retries 10 --timeout 120 --prefix=/install -r $REQUIREMENTS
# layer terpisah supaya torch (beberapa GB) tidak diunduh ulang; --no-deps karena torch sudah ada
COPY requirements-chronos.txt .
RUN pip install --no-cache-dir --retries 10 --timeout 120 --no-deps --prefix=/install -r requirements-chronos.txt

COPY requirements-auth.txt .
RUN pip install --no-cache-dir --retries 10 --timeout 120 --prefix=/install -r requirements-auth.txt

FROM python:3.12-slim
WORKDIR /app
COPY --from=builder /install /usr/local
COPY . .
CMD ["uvicorn", "api.main:app", "--host", "0.0.0.0", "--port", "8000", "--ws-max-size", "4096"]

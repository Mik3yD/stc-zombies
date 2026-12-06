# Room-code relay for online co-op (production/multiplayer-plan.md, stage 6). Built and run by
# Fly.io: see fly.toml next to this file.   flyctl deploy tools/relay
FROM python:3.12-slim
WORKDIR /app
COPY relay_server.py .
ENV PYTHONUNBUFFERED=1 \
    PORT=8080
EXPOSE 8080
CMD ["python", "relay_server.py", "--host", "0.0.0.0"]

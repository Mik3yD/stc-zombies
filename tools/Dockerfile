# Community kill counter server (story 004, TD-004). Built and run by Fly.io: see tools/fly.toml.
#   flyctl deploy tools
FROM python:3.12-slim
WORKDIR /app
COPY kill_counter_server.py .
ENV PYTHONUNBUFFERED=1 \
    PORT=8080 \
    KILL_COUNTER_STORE=/data/kill_counter_total.json
EXPOSE 8080
CMD ["python", "kill_counter_server.py", "--host", "0.0.0.0"]

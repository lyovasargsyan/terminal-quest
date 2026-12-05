#!/usr/bin/env bash
# Starts the app in the background, logs to app.log, writes the PID to .app.pid.
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PIDFILE="$ROOT/.app.pid"
LOGFILE="$ROOT/app.log"
PORT="${PORT:-8080}"
JAR="${JAR:-$HOME/incoming/terminal-quest-app.jar}"
JAVA_BIN="${JAVA_BIN:-/usr/lib/jvm/java-26-openjdk-amd64/bin/java}"

if [ ! -x "$JAVA_BIN" ]; then
  JAVA_BIN="$(command -v java || true)"
fi
[ -n "$JAVA_BIN" ] || { echo "Java not found" >&2; exit 1; }
[ -f "$JAR" ] || { echo "JAR not found: $JAR" >&2; exit 1; }

if [ -f "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
  echo "Already running (PID $(cat "$PIDFILE"))" >&2
  exit 1
fi

nohup "$JAVA_BIN" -jar "$JAR" >> "$LOGFILE" 2>&1 < /dev/null &
PID=$!
echo "$PID" > "$PIDFILE"

for _ in $(seq 1 20); do
  if ! kill -0 "$PID" 2>/dev/null; then
    echo "App exited during startup. See $LOGFILE" >&2
    rm -f "$PIDFILE"
    exit 1
  fi
  if curl -fs "http://localhost:$PORT/health" >/dev/null 2>&1; then
    echo "Started PID $PID, /health OK on port $PORT, log: $LOGFILE"
    exit 0
  fi
  sleep 1
done

echo "PID $PID is running but /health did not answer in 20 s. See $LOGFILE" >&2
exit 1

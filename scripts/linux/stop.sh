#!/usr/bin/env bash
# Stops the app only if the PID in .app.pid really belongs to it.
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PIDFILE="$ROOT/.app.pid"
JAR_NAME="${JAR_NAME:-terminal-quest-app.jar}"

[ -f "$PIDFILE" ] || { echo "No PID file, nothing to stop"; exit 0; }
PID="$(cat "$PIDFILE")"

if ! kill -0 "$PID" 2>/dev/null; then
  echo "Process $PID is not running, removing stale PID file"
  rm -f "$PIDFILE"
  exit 0
fi

if ! tr '\0' ' ' < "/proc/$PID/cmdline" | grep -q "$JAR_NAME"; then
  echo "PID $PID is not $JAR_NAME, refusing to stop it" >&2
  exit 1
fi

kill "$PID"
for _ in $(seq 1 10); do
  if ! kill -0 "$PID" 2>/dev/null; then
    rm -f "$PIDFILE"
    echo "Stopped PID $PID"
    exit 0
  fi
  sleep 1
done

echo "PID $PID still running after 10 s. Try: kill -9 $PID" >&2
exit 1

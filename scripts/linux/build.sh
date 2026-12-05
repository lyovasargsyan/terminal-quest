#!/usr/bin/env bash
# Builds the sample app with Gradle and reports the result.
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
APP_DIR="$ROOT/sample-app"
JAR="$APP_DIR/build/libs/terminal-quest-app.jar"

command -v java >/dev/null 2>&1 || { echo "Java not found. Install a JDK first." >&2; exit 1; }
[ -f "$APP_DIR/gradlew" ] || { echo "gradlew not found in $APP_DIR" >&2; exit 1; }

cd "$APP_DIR" || exit 1
bash ./gradlew build
status=$?
if [ "$status" -ne 0 ]; then
  echo "Build failed (exit code $status)" >&2
  exit "$status"
fi

[ -f "$JAR" ] || { echo "Build finished but $JAR is missing" >&2; exit 1; }
echo "Build OK: $JAR"

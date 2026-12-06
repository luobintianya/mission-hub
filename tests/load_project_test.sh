#!/usr/bin/env bash
# Self-check for hooks/load-project.sh: drives the hook against a stub Hub and asserts on
# what the hook printed and what the stub received.
# Run: bash tests/load_project_test.sh   (needs bash, git, curl, python3)
set -euo pipefail

PLUGIN_DIR="$(cd "$(dirname "$0")/.." && pwd)"
HOOK="$PLUGIN_DIR/hooks/load-project.sh"
WORK="$(mktemp -d)"
trap 'kill %1 2>/dev/null; wait %1 2>/dev/null || true; rm -rf "$WORK"' EXIT

mkdir -p "$WORK/home/.mission-hub" "$WORK/.vali/plugins/cache/mission-hub/mission-hub/1.5.0"
printf 'filetok\n' > "$WORK/home/.mission-hub/token"
printf '## stub rules\n' > "$WORK/body.md"

# The stub answers from body.md; the projectId values below select non-200 responses.
STUB_LOG="$WORK/stub.log" STUB_PORT="$WORK/port" STUB_BODY="$WORK/body.md" python3 - <<'PY' &
import http.server, os
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        with open(os.environ['STUB_LOG'], 'a') as f:
            f.write(self.headers.get('Authorization', '') + ' ' + self.path + '\n')
        code = 200
        if 'projectId=denied' in self.path: code = 401
        if 'projectId=nomatch' in self.path: code = 404
        if 'projectId=empty' in self.path: code = 204
        self.send_response(code)
        self.end_headers()
        if code == 200:
            self.wfile.write(open(os.environ['STUB_BODY'], 'rb').read())
    def log_message(self, *a): pass
srv = http.server.HTTPServer(('127.0.0.1', 0), H)
open(os.environ['STUB_PORT'], 'w').write(str(srv.server_port))
srv.serve_forever()
PY
for _ in $(seq 100); do [[ -s "$WORK/port" ]] && break; sleep 0.05; done
PORT="$(cat "$WORK/port")"

git init -q "$WORK/repo"
git -C "$WORK/repo" remote add origin https://github.com/acme/widgets.git
git -C "$WORK/repo" remote add upstream git@github.com:acme/widgets.git

export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1 HOME="$WORK/none"
requests() { grep -c . "$WORK/stub.log" 2>/dev/null || echo 0; }
run() {  # run <hub-url> [VAR=value ...] -> prints hook stdout
  local hub="$1"; shift
  env MISSION_HUB_URL="$hub" CLAUDE_PROJECT_DIR="$WORK/repo" "$@" bash "$HOOK"
}
fail() { echo "FAIL: $1" >&2; exit 1; }

out="$(run "http://127.0.0.1:$PORT" MISSION_TOKEN=tok)"
[[ "$out" == "## stub rules" ]] || fail "matched project: got '$out'"
line="$(tail -n 1 "$WORK/stub.log")"
[[ "$line" == "Bearer tok /taskboard/api/v1/project-context?repo="* ]] || fail "request line: $line"
[[ "$(grep -o 'repo=' <<<"$line" | wc -l | tr -d ' ')" == 2 ]] || fail "expected both remotes: $line"

out="$(run "http://127.0.0.1:$PORT" MISSION_PROJECT_ID=denied)"
[[ "$out" == *令牌* ]] || fail "401 hint: got '$out'"

for id in nomatch empty; do
  out="$(run "http://127.0.0.1:$PORT" MISSION_PROJECT_ID=$id MISSION_TOKEN=tok)"
  [[ -z "$out" ]] || fail "$id must be silent: got '$out'"
done
[[ "$(tail -n 1 "$WORK/stub.log")" == *"projectId=empty"* ]] || fail "project id must be sent as projectId"

out="$(run "http://127.0.0.1:$PORT")"
[[ "$out" == *令牌* ]] || fail "missing token hint: got '$out'"
[[ "$(tail -n 1 "$WORK/stub.log")" == *"projectId=empty"* ]] || fail "missing token must not call the Hub"

out="$(HOME="$WORK/home" run "http://127.0.0.1:$PORT" CLAUDE_PLUGIN_ROOT="$WORK/.vali/plugins/cache/mission-hub/mission-hub/1.5.0")"
[[ "$out" == "## stub rules" ]] || fail "token file: got '$out'"
line="$(tail -n 1 "$WORK/stub.log")"
[[ "$line" == "Bearer filetok "* ]] || fail "token file must be read from ~/.mission-hub/token: $line"
[[ "$line" == *"engine=vali"* ]] || fail "engine detected from plugin root: $line"

# Vali also names itself through the session env file when the plugin lives outside ~/.vali.
line="$(run "http://127.0.0.1:$PORT" MISSION_TOKEN=tok CLAUDE_PLUGIN_ROOT="$WORK/plain" CLAUDE_ENV_FILE="$WORK/home/.vali/session-env/s1/x.sh" | tail -c 0; tail -n 1 "$WORK/stub.log")"
[[ "$line" == *"engine=vali"* ]] || fail "engine detected from Vali env file: $line"

# ZCode exports its own variables; the working directory comes from ZCODE_PROJECT_DIR.
line="$(env MISSION_HUB_URL="http://127.0.0.1:$PORT" MISSION_TOKEN=tok ZCODE_PLUGIN_ROOT="$WORK/plain" ZCODE_PROJECT_DIR="$WORK/repo" CLAUDE_PROJECT_DIR="" bash "$HOOK" >/dev/null; tail -n 1 "$WORK/stub.log")"
[[ "$line" == *"engine=zcode"* && "$line" == *"repo=https%3a%2f%2fgithub.com%2facme%2fwidgets.git"* ]] || fail "ZCode hook must send its engine and directory: $line"

# An explicit engine wins, and an unrecognizable client sends an empty engine.
line="$(run "http://127.0.0.1:$PORT" MISSION_TOKEN=tok MISSION_ENGINE=zcode CLAUDE_PLUGIN_ROOT="$WORK/.vali/x" | tail -c 0; tail -n 1 "$WORK/stub.log")"
[[ "$line" == *"engine=zcode"* ]] || fail "MISSION_ENGINE must win: $line"
line="$(run "http://127.0.0.1:$PORT" MISSION_TOKEN=tok CLAUDE_PLUGIN_ROOT="$WORK/plain" CLAUDE_ENV_FILE="" | tail -c 0; tail -n 1 "$WORK/stub.log")"
[[ "$line" == *"&engine=" ]] || fail "unrecognized client must send an empty engine: $line"

before="$(requests)"
out="$(run "http://127.0.0.1:9" MISSION_TOKEN=tok)" && [[ -z "$out" ]] || fail "unreachable Hub must be silent and exit 0"
out="$(MISSION_HUB_URL="http://127.0.0.1:$PORT" MISSION_TOKEN=tok CLAUDE_PROJECT_DIR="$WORK" bash "$HOOK")"
[[ -z "$out" && "$(requests)" == "$before" ]] || fail "directory without remotes must not call the Hub"

# ZCode copies the plugin without the executable bit, so the command in hooks.json must not rely on it.
cp -R "$PLUGIN_DIR" "$WORK/noexec" && chmod -x "$WORK/noexec/hooks/load-project.sh"
hook_command="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["hooks"]["SessionStart"][0]["hooks"][0]["command"])' "$WORK/noexec/hooks/hooks.json")"
before="$(requests)"
out="$(cd "$WORK/repo" && MISSION_HUB_URL="http://127.0.0.1:$PORT" MISSION_TOKEN=tok CLAUDE_PROJECT_DIR="$WORK/repo" \
  CLAUDE_PLUGIN_ROOT="$WORK/noexec" bash -c "$hook_command" 2>&1 || true)"
[[ "$out" == "## stub rules" && "$(requests)" == "$((before + 1))" ]] || fail "hooks.json command must run without the executable bit: '$out'"

# Global active-project.json (/project use) works even in a directory without git remotes.
printf '{"projectId":"proj_global","name":"Global Proj"}\n' > "$WORK/home/.mission-hub/active-project.json"
out="$(HOME="$WORK/home" MISSION_HUB_URL="http://127.0.0.1:$PORT" CLAUDE_PROJECT_DIR="$WORK" bash "$HOOK")"
[[ "$out" == "## stub rules" ]] || fail "active-project.json: got '$out'"
line="$(tail -n 1 "$WORK/stub.log")"
[[ "$line" == *"projectId=proj_global"* ]] || fail "active-project.json must send projectId=proj_global: $line"

# Workspace-level .mission-hub/project.json (/project bind) takes precedence over active-project.json.
mkdir -p "$WORK/repo/.mission-hub"
printf '{"projectId":"proj_ws","name":"Workspace Proj"}\n' > "$WORK/repo/.mission-hub/project.json"
out="$(HOME="$WORK/home" run "http://127.0.0.1:$PORT")"
[[ "$out" == "## stub rules" ]] || fail "workspace project.json: got '$out'"
line="$(tail -n 1 "$WORK/stub.log")"
[[ "$line" == *"projectId=proj_ws"* ]] || fail "workspace project.json must win over active-project.json: $line"

# Explicit MISSION_PROJECT_ID still wins over workspace and global bindings.
out="$(HOME="$WORK/home" run "http://127.0.0.1:$PORT" MISSION_PROJECT_ID=proj_env)"
[[ "$out" == "## stub rules" ]] || fail "env override: got '$out'"
line="$(tail -n 1 "$WORK/stub.log")"
[[ "$line" == *"projectId=proj_env"* ]] || fail "MISSION_PROJECT_ID must win over files: $line"

# Antigravity root hooks.json runs from plugin root, reads cwd from stdin JSON, and emits injectSteps JSON.
agy_cmd="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["mission-hub-load-project"]["SessionStart"][0]["command"])' "$PLUGIN_DIR/hooks.json")"
agy_out="$(cd "$PLUGIN_DIR" && printf '{"cwd":"%s","hookEventName":"SessionStart"}\n' "$WORK/repo" \
  | MISSION_HUB_URL="http://127.0.0.1:$PORT" MISSION_TOKEN=tok bash -c "$agy_cmd")"
agy_msg="$(python3 -c 'import json,sys; d=json.loads(sys.argv[1]); print(d["injectSteps"][0]["systemMessage"]["systemMessage"])' "$agy_out")"
[[ "$agy_msg" == "## stub rules" ]] || fail "antigravity hook injectSteps: got '$agy_out'"
line="$(tail -n 1 "$WORK/stub.log")"
[[ "$line" == *"engine=antigravity"* ]] || fail "antigravity hook must send engine=antigravity: $line"

# Antigravity hook outputs empty JSON object when Hub returns silent status (404/204).
agy_empty="$(cd "$PLUGIN_DIR" && printf '{"cwd":"%s"}\n' "$WORK/repo" \
  | MISSION_HUB_URL="http://127.0.0.1:$PORT" MISSION_TOKEN=tok MISSION_PROJECT_ID=nomatch bash -c "$agy_cmd")"
[[ "$agy_empty" == "{}" ]] || fail "antigravity silent response must be '{}': got '$agy_empty'"

echo "ok: load-project hook"

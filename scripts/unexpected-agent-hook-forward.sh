#!/usr/bin/env bash
# Forward stdin (hook JSON) to The Unexpected Agent localhost bridge.
# When the app is not running, exits 0 and stays quiet (hooks should not fail the agent).
# Set UNEXPECTED_AGENT_HOOK_VERBOSE=1 (or PETDOCK_HOOK_VERBOSE=1) to print a hint on failure.
set -uo pipefail
PORT="${AGENT_HOOK_PORT:-${PETDOCK_HOOK_PORT:-9781}}"
URL_PATH="/unexpected-agent/hook"
if curl -fsS -X POST "http://127.0.0.1:${PORT}${URL_PATH}" \
	-H "Content-Type: application/json" \
	--data-binary @- \
	2>/dev/null; then
	exit 0
fi
if [ "${UNEXPECTED_AGENT_HOOK_VERBOSE:-${PETDOCK_HOOK_VERBOSE:-0}}" = "1" ]; then
	echo "Unexpected Agent not running — start the app for hook feedback (127.0.0.1:${PORT}${URL_PATH})." >&2
fi
exit 0

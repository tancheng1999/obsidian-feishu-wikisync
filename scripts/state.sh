#!/bin/bash
# Read/write .feishu-sync.json state file
# Usage:
#   bash state.sh <vault_root> get                    — read entire state
#   bash state.sh <vault_root> get-field <field>      — read a top-level field
#   bash state.sh <vault_root> set <json_patch>       — merge JSON patch into state
#   bash state.sh <vault_root> get-mapping <path>     — get mapping for a file path
#   bash state.sh <vault_root> set-mapping <path> <json> — set mapping for a file path

VAULT_ROOT="$1"
ACTION="$2"
STATE_FILE="$VAULT_ROOT/.feishu-sync.json"

if [ ! -f "$STATE_FILE" ] && [ "$ACTION" != "init" ]; then
  echo "Error: State file not found at $STATE_FILE" >&2
  echo "Run 'init' workflow first." >&2
  exit 1
fi

case "$ACTION" in
  get)
    cat "$STATE_FILE"
    ;;
  get-field)
    jq -r ".$3 // empty" "$STATE_FILE"
    ;;
  set)
    echo "$3" | jq -s '.[0] * .[1]' "$STATE_FILE" - > "$STATE_FILE.tmp" && \
      mv "$STATE_FILE.tmp" "$STATE_FILE"
    ;;
  get-mapping)
    jq -r ".mappings[\"$3\"] // empty" "$STATE_FILE"
    ;;
  set-mapping)
    jq --arg path "$3" --argjson val "$4" '.mappings[$path] = $val' "$STATE_FILE" > "$STATE_FILE.tmp" && \
      mv "$STATE_FILE.tmp" "$STATE_FILE"
    ;;
  delete-mapping)
    jq --arg path "$3" 'del(.mappings[$path])' "$STATE_FILE" > "$STATE_FILE.tmp" && \
      mv "$STATE_FILE.tmp" "$STATE_FILE"
    ;;
  init)
    echo "$3" > "$STATE_FILE"
    ;;
  *)
    echo "Usage: state.sh <vault_root> {get|get-field|set|get-mapping|set-mapping|delete-mapping|init} [args]" >&2
    exit 1
    ;;
esac

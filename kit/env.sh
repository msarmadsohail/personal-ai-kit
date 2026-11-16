# Sourced by the start and test scripts. Keeps every file OpenCode writes inside the kit folder,
# so the kit is self-contained and nothing lands in the user profile of the machine it runs on.
KIT_W=$(cygpath -m "$KIT" 2>/dev/null || echo "$KIT")
STATE_W=${PAI_STATE_DIR:-$KIT_W/agent/state}
export XDG_CONFIG_HOME="$STATE_W/config" XDG_DATA_HOME="$STATE_W/data"
export XDG_CACHE_HOME="$STATE_W/cache" XDG_STATE_HOME="$STATE_W/state"
export OPENCODE_DISABLE_AUTOUPDATE=1 OPENCODE_DISABLE_CLAUDE_CODE=1
mkdir -p "$STATE_W"

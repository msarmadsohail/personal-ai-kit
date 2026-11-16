# Sourced by the start and test scripts. Keeps every file OpenCode writes inside the kit folder,
# so the kit is self-contained and nothing lands in the user profile of the machine it runs on.
KIT_W=$(cygpath -m "$KIT" 2>/dev/null || echo "$KIT")
export XDG_CONFIG_HOME="$KIT_W/agent/state/config" XDG_DATA_HOME="$KIT_W/agent/state/data"
export XDG_CACHE_HOME="$KIT_W/agent/state/cache" XDG_STATE_HOME="$KIT_W/agent/state/state"
export OPENCODE_DISABLE_AUTOUPDATE=1 OPENCODE_DISABLE_CLAUDE_CODE=1
mkdir -p "$KIT/agent/state"

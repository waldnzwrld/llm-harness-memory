# memory-lock.sh — single-instance lock helpers shared by memory-hook, memory-consolidate,
# and memory-dump. Sourced (installed beside them in ~/.local/bin), never executed.
#
# The lock is an atomic mkdir dir holding its holder's PID (macOS has no flock). It is stale
# only once that process is gone, so a long run is never taken over. A PID-less lock
# (mid-acquire, or left by an older version) counts as live until 60 min old.
lock_live() {
  local pid
  pid="$(cat "$1/pid" 2>/dev/null)"
  case "$pid" in
    ''|*[!0-9]*) [ -d "$1" ] && [ -z "$(find "$1" -maxdepth 0 -mmin +60 2>/dev/null)" ] ;;
    *) kill -0 "$pid" 2>/dev/null ;;
  esac
}
# lock_take <dir>: 0 if acquired (recording $$). A stale lock is cleared under a short-lived
# takeover mutex, so two contenders can never both clear it and both acquire.
lock_take() {
  if ! mkdir "$1" 2>/dev/null; then
    lock_live "$1" && return 1
    [ -n "$(find "$1.takeover" -maxdepth 0 -mmin +1 2>/dev/null)" ] && rm -rf "$1.takeover"
    mkdir "$1.takeover" 2>/dev/null || return 1
    if lock_live "$1" || { rm -rf "$1"; ! mkdir "$1" 2>/dev/null; }; then
      rmdir "$1.takeover" 2>/dev/null
      return 1
    fi
    rmdir "$1.takeover" 2>/dev/null
  fi
  printf '%s' "$$" > "$1/pid"
}

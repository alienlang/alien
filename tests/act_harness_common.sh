# Shared process and scratch lifecycle for the POSIX TCP actor wire harnesses.
# The caller preflights Python, sets RUN_PFX, and provides act_init's scratch parent.
act_init() {
  mkdir -p -- "$1"
  act_parent=$(CDPATH= cd -- "$1" && pwd -P)
  W=$(mktemp -d -- "$act_parent/alien-act.XXXXXX")
  act_pids=''
  trap 'act_cleanup' 0
  trap 'exit 129' HUP
  trap 'exit 130' INT
  trap 'exit 143' TERM
  # The wire tests are always loopback-only, regardless of the caller's environment.
  export ALIEN_NODE_BIND=127.0.0.1
  export LC_ALL=C
}

act_cleanup() {
  for act_pid in $act_pids; do kill "$act_pid" 2>/dev/null || :; done
  for act_pid in $act_pids; do wait "$act_pid" 2>/dev/null || :; done
  rm -rf -- "$W"
}

act_track() { act_pids="$act_pids $1"; }

act_forget() {
  act_kept=''
  for act_pid in $act_pids; do
    if [ "$act_pid" != "$1" ]; then act_kept="$act_kept $act_pid"; fi
  done
  act_pids=$act_kept
}

act_wait() {
  act_status=0
  wait "$1" || act_status=$?
  act_forget "$1"
  return "$act_status"
}

# Ask the kernel for a free port by binding port 0. Wait for the launched fixture's own
# listening socket (not a probe connection, which would consume a handshake slot).
# Sets ACT_PID (waitable job), ACT_SERVER (actual server PID), and ACT_PORT.
act_listen() {
  act_log=$1; act_bin=$2; act_mode=${3:-plain}
  act_pidfile="$act_log.pid"
  if [ "$act_mode" = timed ]; then
    /usr/bin/time -v /bin/sh -c 'printf "%s\n" "$$" > "$1"; shift; exec "$@"' sh \
      "$act_pidfile" ${RUN_PFX:+"$RUN_PFX"} "$act_bin" --call main --args '(0)' > "$act_log" 2>&1 &
  else
    ${RUN_PFX:+"$RUN_PFX"} "$act_bin" --call main --args '(0)' > "$act_log" 2>&1 &
  fi
  ACT_PID=$!; act_track "$ACT_PID"
  ACT_SERVER=$ACT_PID
  if [ "$act_mode" = timed ]; then
    # Track the real server even if interrupted before its readiness check returns.
    act_attempts=0
    while [ ! -s "$act_pidfile" ] && kill -0 "$ACT_PID" 2>/dev/null; do
      act_attempts=$((act_attempts + 1))
      [ "$act_attempts" -lt 300 ] || break
      sleep 0.05
    done
    if ! read -r ACT_SERVER < "$act_pidfile"; then
      echo "FAIL: could not start timed listener (log: $(head -c 400 "$act_log"))" >&2
      return 1
    fi
    act_track "$ACT_SERVER"
  fi
  if ! ACT_PORT=$(python3 -I - "$ACT_SERVER" <<'PY'
import os, sys, time
from pathlib import Path

pid = sys.argv[1]
fds = Path('/proc') / pid / 'fd'
deadline = time.monotonic() + 15
while time.monotonic() < deadline:
    try:
        sockets = set()
        for fd in fds.iterdir():
            try:
                name = os.readlink(fd)
            except FileNotFoundError:
                continue
            if name.startswith('socket:['):
                sockets.add(name[8:-1])
    except FileNotFoundError:
        break
    if sockets:
        with open('/proc/net/tcp') as table:
            next(table)
            for line in table:
                fields = line.split()
                if fields[3] == '0A' and fields[9] in sockets and fields[1].startswith('0100007F:'):
                    print(int(fields[1].split(':')[1], 16))
                    sys.exit(0)
    time.sleep(0.05)
sys.exit(1)
PY
  ); then
    echo "FAIL: listener $act_bin did not become ready (log: $(head -c 400 "$act_log"))" >&2
    return 1
  fi
}

# Forget the timed subprocess when its wrapper has reaped it.
act_wait_server() {
  act_rc=0
  act_wait "$1" || act_rc=$?
  if [ "$1" != "$2" ]; then act_forget "$2"; fi
  return "$act_rc"
}

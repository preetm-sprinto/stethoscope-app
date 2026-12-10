# Sourced inside a desktop container. Starts what a desktop login starts, as
# far as the agent can see it: the session environment a display manager sets
# from the distro's own session file, a D-Bus session bus, and on X desktops
# an X server and the real screen locker.
#
#   fresh_session     wipe the user's settings and start a new session
#   restart_x <min>   restart X with this screen saver timeout (0 = off);
#                     Xvfb ignores `xset s`, so the timeout is a start flag
#   start_locker      start $DRS_LOCKER and wait until it runs
#   stop_locker       stop it

DISPLAY_NUM=:99
DRS_X_MINUTES=${DRS_X_MINUTES:-10}
# where scenarios write system-wide defaults; removed between scenarios
DRS_SYSTEM_FILES="/etc/xdg/kscreenlockerrc /usr/local/share/cosmic"

session_file() {
  for dir in /usr/share/xsessions /usr/share/wayland-sessions; do
    [ -f "$dir/$DRS_SESSION.desktop" ] && { echo "$dir/$DRS_SESSION.desktop"; return 0; }
  done
  echo "no session file $DRS_SESSION.desktop" >&2
  return 1
}

# as gdm, lightdm and sddm do: DesktopNames (;-list) becomes the :-list in
# XDG_CURRENT_DESKTOP, and the session file's name is the session
session_env() {
  file=$(session_file) || return 1
  XDG_CURRENT_DESKTOP=$(sed -n 's/^DesktopNames=//p' "$file" | head -1 | tr ';' ':' | sed 's/:$//')
  XDG_SESSION_DESKTOP=$DRS_SESSION
  DESKTOP_SESSION=$DRS_SESSION
  export XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP DESKTOP_SESSION
  # no DesktopNames (Mint's cinnamon.desktop): the display manager sets
  # nothing, and the desktop's own session manager sets it later
  [ -n "$XDG_CURRENT_DESKTOP" ] || unset XDG_CURRENT_DESKTOP
}

stop_session() {
  stop_locker
  [ -n "${DRS_X_PID:-}" ] && kill "$DRS_X_PID" 2>/dev/null
  [ -n "${DRS_BUS_PID:-}" ] && kill "$DRS_BUS_PID" 2>/dev/null
  DRS_X_PID= DRS_BUS_PID=
  pkill -f '(dconf-service|xfconfd)' 2>/dev/null
  sleep 0.3
}

restart_x() {
  command -v Xvfb >/dev/null || return 0
  [ -n "${DRS_X_PID:-}" ] && kill "$DRS_X_PID" 2>/dev/null && sleep 0.3
  rm -f /tmp/.X99-lock
  Xvfb "$DISPLAY_NUM" -s "$1" -nolisten tcp >/dev/null 2>&1 &
  DRS_X_PID=$!
  export DISPLAY=$DISPLAY_NUM
  for _ in 1 2 3 4 5 6 7 8 9 10; do xset q >/dev/null 2>&1 && return 0; sleep 0.3; done
  echo "X did not start" >&2
  return 1
}

fresh_session() {
  stop_session
  rm -rf "$HOME/.config" "$HOME/.local/share" "$HOME/.cache" $DRS_SYSTEM_FILES
  mkdir -p "$HOME/.config"
  session_env || return 1
  DBUS_SESSION_BUS_ADDRESS=$(dbus-daemon --session --fork --print-address=1 --print-pid=3 3>/tmp/bus.pid | head -1)
  DRS_BUS_PID=$(cat /tmp/bus.pid)
  export DBUS_SESSION_BUS_ADDRESS
  restart_x "$DRS_X_MINUTES"
}

# the locker's process, matched on its command line as the agent does
# (pgrep -x can't match names over 15 characters)
locker_running() { pgrep -f "^([^ ]*/)?$DRS_LOCKER( |$)" >/dev/null; }

start_locker() {
  [ -n "${DRS_LOCKER:-}" ] || return 0
  if [ -n "${DRS_LOCKER_STANDIN:-}" ]; then
    # a process with the locker's name and path, for lockers that can't run
    # without systemd-logind (see the image's Dockerfile)
    "$DRS_LOCKER_STANDIN" infinity >/tmp/locker.log 2>&1 &
  else
    "$DRS_LOCKER" >/tmp/locker.log 2>&1 &
  fi
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    sleep 0.5
    locker_running && return 0
  done
  echo "$DRS_LOCKER did not stay up: $(grep -v dbind-WARNING /tmp/locker.log | tail -3)" >&2
  return 1
}

stop_locker() {
  [ -n "${DRS_LOCKER:-}" ] && pkill -f "^([^ ]*/)?$DRS_LOCKER( |$)" 2>/dev/null
  return 0
}

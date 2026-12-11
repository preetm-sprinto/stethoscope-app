# Screen-lock scenarios, one function per desktop (DRS_DESKTOP in the image).
# `scenario <name> <expected seconds or -1> <setup command...>` starts a fresh
# session, runs the setup, then compares. Settings are changed with each
# desktop's own tools, the way its Settings app writes them.

scenarios_gnome() {
  scenario defaults 300 true
  scenario idle-600-delay-30 630 gnome_set 600 30
  scenario idle-never -1 gsettings set org.gnome.desktop.session idle-delay 0
  scenario lock-off -1 gsettings set org.gnome.desktop.screensaver lock-enabled false
  scenario lock-screen-disabled -1 gsettings set org.gnome.desktop.lockdown disable-lock-screen true
}
# Unity 7 reads the same keys and locks by the same rule
scenarios_unity() { scenarios_gnome; }
gnome_set() {
  gsettings set org.gnome.desktop.session idle-delay "$1" &&
    gsettings set org.gnome.desktop.screensaver lock-delay "$2"
}

scenarios_kde() {
  scenario defaults 305 true
  scenario timeout-10-grace-30 630 kde_set Timeout 10 LockGrace 30
  scenario autolock-off -1 kde_set Autolock false
  scenario timeout-0 -1 kde_set Timeout 0
  scenario lock-off -1 kde_set Lock false
  # Plasma 6 only: Plasma 5's kscreenlocker has no RequirePassword
  command -v kwriteconfig6 >/dev/null && scenario require-password-off -1 kde_set RequirePassword false
  # an admin's default in /etc/xdg, then one the user can't override ([$i])
  scenario system-timeout-3 185 kde_system "Timeout=3"
  scenario system-locked-timeout-3 185 kde_locked_over_user_20
}
kwrite() { if command -v kwriteconfig6 >/dev/null; then kwriteconfig6 "$@"; else kwriteconfig5 "$@"; fi; }
kde_set() {
  while [ $# -gt 1 ]; do
    kwrite --file kscreenlockerrc --group Daemon --key "$1" "$2" || return 1
    shift 2
  done
}
kde_system() { mkdir -p /etc/xdg && printf '[Daemon]\n%s\n' "$1" >/etc/xdg/kscreenlockerrc; }
# the user's 20 min was saved before the admin locked the key (kwriteconfig
# refuses to write a locked key)
kde_locked_over_user_20() {
  kde_set Timeout 20 &&
    mkdir -p /etc/xdg && printf '[Daemon][$i]\nTimeout=3\n' >/etc/xdg/kscreenlockerrc
}

scenarios_cinnamon() {
  scenario defaults 900 true
  scenario idle-600-delay-30 630 cinnamon_set 600 30
  scenario idle-never -1 gsettings set org.cinnamon.desktop.session idle-delay 0
  scenario lock-off -1 gsettings set org.cinnamon.desktop.screensaver lock-enabled false
}
cinnamon_set() {
  gsettings set org.cinnamon.desktop.session idle-delay "$1" &&
    gsettings set org.cinnamon.desktop.screensaver lock-delay "$2"
}

scenarios_mate() {
  scenario defaults 300 true
  # both are minutes
  scenario idle-10-delay-2 720 mate_set 10 2
  scenario idle-activation-off -1 gsettings set org.mate.screensaver idle-activation-enabled false
  scenario lock-off -1 gsettings set org.mate.screensaver lock-enabled false
  scenario lock-screen-disabled -1 gsettings set org.mate.lockdown disable-lock-screen true
}
mate_set() {
  gsettings set org.mate.session idle-delay "$1" &&
    gsettings set org.mate.screensaver lock-delay "$2"
}

scenarios_xfce() {
  case "$DRS_LOCKER" in
  xfce4-screensaver)
    scenario defaults 300 start_locker
    scenario delays-10-1 660 xfce_set_and_start /saver/idle-activation/delay int 10 /lock/saver-activation/delay int 1
    scenario saver-off -1 xfce_set_and_start /saver/enabled bool false
    scenario idle-activation-off -1 xfce_set_and_start /saver/idle-activation/enabled bool false
    scenario lock-off -1 xfce_set_and_start /lock/enabled bool false
    scenario lock-with-saver-off -1 xfce_set_and_start /lock/saver-activation/enabled bool false
    # below 1 min counts as 10; each delay stops at 480 min
    scenario idle-0-lock-600 29400 xfce_set_and_start /saver/idle-activation/delay int 0 /lock/saver-activation/delay int 600
    scenario no-locker-running -1 true
    ;;
  light-locker)
    # the X screen saver starts after 5 min; light-locker locks 5 s later
    scenario x-saver-5-min 305 x_and_start 5
    scenario late-locking 305 light_locker_set late-locking true
    scenario lock-after-off -1 light_locker_set lock-after-screensaver 0
    scenario x-saver-off -1 x_and_start 0
    scenario no-locker-running -1 restart_x 5
    ;;
  esac
}
xfce_set_and_start() {
  while [ $# -gt 2 ]; do
    xfconf-query -c xfce4-screensaver -p "$1" -n -t "$2" -s "$3" || return 1
    shift 3
  done
  start_locker
}
x_and_start() { restart_x "$1" && start_locker; }
light_locker_set() { gsettings set apps.light-locker "$1" "$2" && x_and_start 5; }

scenarios_cosmic() {
  scenario defaults 900 start_locker
  scenario user-5-min 300 cosmic_write_and_start "$HOME/.config" "Some(300000)"
  scenario user-never -1 cosmic_write_and_start "$HOME/.config" "None"
  scenario system-10-min 600 cosmic_write_and_start /usr/local/share "Some(600000)"
  scenario user-over-system 300 cosmic_both
  # only cosmic-idle locks, whatever the settings say
  scenario no-cosmic-idle -1 true
}
cosmic_write() {
  mkdir -p "$1/cosmic/com.system76.CosmicIdle/v1" &&
    printf '%s' "$2" >"$1/cosmic/com.system76.CosmicIdle/v1/screen_off_time"
}
cosmic_write_and_start() { cosmic_write "$1" "$2" && start_locker; }
cosmic_both() {
  cosmic_write /usr/local/share "Some(600000)" && cosmic_write_and_start "$HOME/.config" "Some(300000)"
}

# a desktop the agent has no reader for: never GNOME's defaults
scenarios_other() {
  scenario unknown-desktop -1 true
}

# Linux desktop tests

Checks what the agent reports on real Linux desktops, before (base branch) and
after (your PR), the way `.github/screen-lock-windows-test` does on a Windows
runner. Every desktop is a Docker image built from its distro, with:

- the distro's own **session file**, from which the harness sets
  `XDG_CURRENT_DESKTOP`, `XDG_SESSION_DESKTOP` and `DESKTOP_SESSION` the way
  gdm, lightdm and sddm do;
- a **D-Bus session bus**, so `gsettings`, dconf and xfconf behave as in a session;
- on XFCE and COSMIC, **the locker's process** (the real xfce4-screensaver,
  with an X server; stand-ins for light-locker and cosmic-idle, see below);
- the desktop's **own tools** to change settings (`gsettings`, `kwriteconfig5/6`,
  `xfconf-query`, config files), as its Settings app does.

Each scenario starts a fresh session, changes settings, then runs the real
resolvers from both versions and checks the PR's answer.

| Image | Distro, desktop |
|---|---|
| gnome-ubuntu-24.04 | Ubuntu 24.04, GNOME 46 with Ubuntu's defaults |
| unity-ubuntu-24.04 | Ubuntu Unity 24.04, Unity 7.7 with its defaults |
| gnome-debian-12 | Debian 12, GNOME 43 |
| kde-plasma5-kubuntu-24.04 | Kubuntu 24.04, Plasma 5.27 |
| kde-plasma6-kali | Kali rolling, Plasma 6 |
| cinnamon-mint-22 | Linux Mint 22 (official image: Mint's packages on Ubuntu 24.04), Cinnamon 6.2 |
| mate-ubuntu-24.04 | Ubuntu MATE 24.04, MATE 1.26 |
| xfce-xubuntu-24.04 | Xubuntu 24.04, XFCE 4.18 + xfce4-screensaver |
| xfce-debian-12 | Debian 12, XFCE + light-locker |
| cosmic-fedora | Fedora, COSMIC (as Pop!_OS 24.04) |
| lxqt-debian-12 | Debian 12, LXQt: a desktop the agent has no reader for |

## Run it

Locally (Docker must already be running; the first build takes a few minutes):

```sh
PR_REF=origin/preetm/dr-sprinto/screen-lock-linux .github/linux-test/run.sh screen-lock
PR_REF=my-branch .github/linux-test/run.sh screen-lock kde-plasma6-kali xfce-debian-12
```

`BASE_REF` defaults to `origin/dev`. Results go to `.linux-test-work/out/`:
`summary.md` (the table), and per desktop one JSON per scenario with both
versions' answers, what they logged, and the PR's raw collector output, ready
to copy into a test fixture.

In CI: push the branch with `.github/workflows/linux-desktops.yml` to a fork
(Actions is off on goSprinto), or run the workflow by hand with a feature,
`pr_ref` and `base_ref`. The table lands in the run's summary; the JSON in its
artifacts.

## Test a new feature

Add `features/<feature>/` with two files:

- `check.js`: `columns` (a label for the table), `want(expected)` (the answer
  the PR must give), `run(load)` (call the resolvers; `load(path)` requires a
  file from the version under test), and optionally `raw(load)` (the PR's raw
  collector output, saved for fixtures). See `features/screen-lock/check.js`.
- `scenarios.sh`: one function per desktop, `scenarios_<DRS_DESKTOP>`, plus
  `scenarios_other` for the rest. Each line is
  `scenario <name> <expected> <setup command...>`.

`session.sh` gives scenarios `restart_x <minutes>`, `start_locker` and
`fresh_session`. A new desktop is one more `desktops/<name>.Dockerfile` (set
`DRS_DESKTOP`, `DRS_SESSION`, and `DRS_LOCKER` if it runs one) and one line in
the workflow's matrix.

## What it can't show

- A real login: no display manager, compositor or systemd, so logind's
  `Desktop` (the agent's fallback when the environment has none) isn't tested.
- That the agent, started from autostart, inherits the session environment.
- Whether a desktop's Settings app writes the key we read. The scenarios use
  the keys from the desktop's source code; a VM with the real Settings app is
  the only check for that.
- light-locker exits without a systemd-logind session, so `xfce-debian-12`
  runs a stand-in process with its name and path; its settings and the X
  screen saver are real. cosmic-idle needs a Wayland compositor, so
  `cosmic-fedora` does the same; its settings files are real.
- Mint's `cinnamon.desktop` has no `DesktopNames`, so `XDG_CURRENT_DESKTOP` is
  unset there, as under a real display manager; cinnamon-session sets
  `X-Cinnamon` only later.
- Everything runs as root in the container.

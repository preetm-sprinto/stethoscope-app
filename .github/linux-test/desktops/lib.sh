#!/bin/sh
# Image-build helper for the desktop images (run as RUN steps).
#   lib.sh apt <packages...>       install with apt, no recommends
#   lib.sh dnf <packages...>       install with dnf, no weak deps
#   lib.sh unpack <packages...>    unpack a package's files only, without its
#                                  dependencies (session files, schemas), from apt or dnf
# Unpacking keeps images small: a display manager only needs a desktop's
# session file to set XDG_CURRENT_DESKTOP, not the whole desktop.
set -eu
cmd=$1; shift
case "$cmd" in
apt)
  apt-get update -qq
  apt-get install -y -qq --no-install-recommends "$@" >/dev/null
  rm -rf /var/lib/apt/lists/*
  ;;
dnf)
  dnf install -y -q --setopt=install_weak_deps=False "$@"
  dnf clean all -q
  ;;
unpack)
  dir=$(mktemp -d)
  cd "$dir"
  if command -v apt-get >/dev/null; then
    apt-get update -qq
    apt-get download -qq -o APT::Sandbox::User=root "$@"
    for deb in ./*.deb; do dpkg-deb -x "$deb" /; done
    rm -rf /var/lib/apt/lists/*
  else
    dnf download -q "$@"
    for rpm in ./*.rpm; do rpm2cpio "$rpm" | (cd / && cpio -idm --quiet); done
  fi
  cd / && rm -rf "$dir"
  if [ -d /usr/share/glib-2.0/schemas ] && command -v glib-compile-schemas >/dev/null; then
    glib-compile-schemas /usr/share/glib-2.0/schemas
  fi
  ;;
*) echo "lib.sh: unknown command $cmd" >&2; exit 2 ;;
esac

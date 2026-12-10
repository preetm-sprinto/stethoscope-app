# Debian 12 GNOME 43
FROM debian:12
ENV DEBIAN_FRONTEND=noninteractive DRS_DESKTOP=gnome DRS_SESSION=gnome
COPY lib.sh /drs/lib.sh
RUN sh /drs/lib.sh apt nodejs procps dbus-daemon ca-certificates libglib2.0-bin dconf-gsettings-backend dconf-service gsettings-desktop-schemas \
 && sh /drs/lib.sh unpack gnome-session-common gnome-session

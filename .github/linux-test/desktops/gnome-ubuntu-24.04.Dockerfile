# Ubuntu 24.04 desktop: GNOME 46 with Ubuntu's own defaults
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive DRS_DESKTOP=gnome DRS_SESSION=ubuntu
COPY lib.sh /drs/lib.sh
RUN sh /drs/lib.sh apt nodejs procps dbus-daemon ca-certificates libglib2.0-bin dconf-gsettings-backend dconf-service gsettings-desktop-schemas ubuntu-settings \
 && sh /drs/lib.sh unpack ubuntu-session

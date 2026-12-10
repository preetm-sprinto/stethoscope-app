# Debian 12 LXQt: a desktop the agent can't read, which must report -1
FROM debian:12
ENV DEBIAN_FRONTEND=noninteractive DRS_DESKTOP=lxqt DRS_SESSION=lxqt
COPY lib.sh /drs/lib.sh
RUN sh /drs/lib.sh apt nodejs procps dbus-daemon ca-certificates libglib2.0-bin dconf-gsettings-backend dconf-service gsettings-desktop-schemas \
 && sh /drs/lib.sh unpack lxqt-session

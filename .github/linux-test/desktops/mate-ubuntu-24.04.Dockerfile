# Ubuntu MATE 24.04: MATE 1.26
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive DRS_DESKTOP=mate DRS_SESSION=mate
COPY lib.sh /drs/lib.sh
RUN sh /drs/lib.sh apt nodejs procps dbus-daemon ca-certificates libglib2.0-bin dconf-gsettings-backend dconf-service mate-desktop-common mate-screensaver-common \
 && sh /drs/lib.sh unpack mate-session-manager

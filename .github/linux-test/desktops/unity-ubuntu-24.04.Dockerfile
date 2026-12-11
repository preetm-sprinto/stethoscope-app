# Ubuntu Unity 24.04: Unity 7.7, which locks with GNOME's keys
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive DRS_DESKTOP=unity DRS_SESSION=unity
COPY lib.sh /drs/lib.sh
RUN sh /drs/lib.sh apt nodejs procps dbus-daemon ca-certificates libglib2.0-bin dconf-gsettings-backend dconf-service gsettings-desktop-schemas ubuntu-settings ubuntu-unity-settings \
 && sh /drs/lib.sh unpack unity-session

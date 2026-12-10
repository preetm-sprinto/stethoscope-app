# Xubuntu 24.04: XFCE 4.18 with xfce4-screensaver, the default locker there
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive DRS_DESKTOP=xfce DRS_SESSION=xubuntu DRS_LOCKER=xfce4-screensaver
COPY lib.sh /drs/lib.sh
RUN sh /drs/lib.sh apt nodejs procps dbus-daemon ca-certificates xfce4-screensaver xfconf libxfconf-0-3 libglib2.0-bin dconf-gsettings-backend dconf-service xvfb xauth x11-xserver-utils \
 && sh /drs/lib.sh unpack xfce4-session xubuntu-default-settings

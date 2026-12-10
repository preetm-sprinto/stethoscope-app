# Debian 12 XFCE: light-locker, which Debian's XFCE task installs
FROM debian:12
# light-locker exits without a systemd-logind session, which a container
# doesn't have. The agent only reads its process, its gsettings and the X
# screen saver timeout, so a stand-in process with light-locker's path runs
# instead (a copy of sleep), next to the real package and settings.
ENV DEBIAN_FRONTEND=noninteractive DRS_DESKTOP=xfce DRS_SESSION=xfce DRS_LOCKER=light-locker \
    DRS_LOCKER_STANDIN=/usr/local/lib/drs-standin/usr/bin/light-locker
COPY lib.sh /drs/lib.sh
RUN sh /drs/lib.sh apt nodejs procps dbus-daemon ca-certificates light-locker xfconf libglib2.0-bin dconf-gsettings-backend dconf-service xvfb xauth x11-xserver-utils \
 && sh /drs/lib.sh unpack xfce4-session \
 && mkdir -p /usr/local/lib/drs-standin/usr/bin && cp /bin/sleep /usr/local/lib/drs-standin/usr/bin/light-locker

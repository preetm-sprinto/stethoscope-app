# Fedora: COSMIC (cosmic-idle), as on Pop!_OS 24.04
FROM fedora:latest
# cosmic-idle needs a Wayland compositor, which a container doesn't run. The
# agent only reads its process and its settings files, so a stand-in process
# with cosmic-idle's name runs instead (a copy of sleep).
ENV DRS_DESKTOP=cosmic DRS_SESSION=cosmic DRS_LOCKER=cosmic-idle \
    DRS_LOCKER_STANDIN=/usr/local/lib/drs-standin/usr/bin/cosmic-idle
COPY lib.sh /drs/lib.sh
RUN sh /drs/lib.sh dnf nodejs procps-ng dbus-daemon cpio cosmic-idle \
 && sh /drs/lib.sh unpack cosmic-session \
 && mkdir -p /usr/local/lib/drs-standin/usr/bin && cp /bin/sleep /usr/local/lib/drs-standin/usr/bin/cosmic-idle

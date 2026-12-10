# Fedora: COSMIC (cosmic-idle), as on Pop!_OS 24.04
FROM fedora:latest
ENV DRS_DESKTOP=cosmic DRS_SESSION=cosmic
COPY lib.sh /drs/lib.sh
RUN sh /drs/lib.sh dnf nodejs procps-ng dbus-daemon cpio cosmic-idle \
 && sh /drs/lib.sh unpack cosmic-session

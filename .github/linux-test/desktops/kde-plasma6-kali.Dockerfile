# Kali rolling: Plasma 6
FROM kalilinux/kali-rolling
ENV DEBIAN_FRONTEND=noninteractive DRS_DESKTOP=kde DRS_SESSION=plasma
COPY lib.sh /drs/lib.sh
RUN sh /drs/lib.sh apt nodejs procps dbus-daemon ca-certificates libkf6config-bin \
 && sh /drs/lib.sh unpack plasma-workspace

# Kubuntu 24.04: Plasma 5.27
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive DRS_DESKTOP=kde DRS_SESSION=plasma
COPY lib.sh /drs/lib.sh
RUN sh /drs/lib.sh apt nodejs procps dbus-daemon ca-certificates libkf5config-bin \
 && sh /drs/lib.sh unpack plasma-workspace

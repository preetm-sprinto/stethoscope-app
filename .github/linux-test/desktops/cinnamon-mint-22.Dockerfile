# Linux Mint 22 (official image): Cinnamon 6.2
FROM linuxmintd/mint22-amd64
ENV DEBIAN_FRONTEND=noninteractive DRS_DESKTOP=cinnamon DRS_SESSION=cinnamon
COPY lib.sh /drs/lib.sh
RUN sh /drs/lib.sh apt nodejs procps dbus-daemon ca-certificates libglib2.0-bin dconf-gsettings-backend dconf-service cinnamon-desktop-data \
 && sh /drs/lib.sh unpack cinnamon-common cinnamon-session

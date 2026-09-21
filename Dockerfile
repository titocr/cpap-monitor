FROM ghcr.io/linuxserver/baseimage-selkies@sha256:3d99d34dab0520a667f03a9c2b8e7af817f6565ff3159083f732c611780f1bea

ARG TARGETARCH
ENV START_DOCKER=false \
    TITLE="Oscar" \
    HARDEN_DESKTOP=true \
    RESTART_APP=false \
    PIXELFLUX_WAYLAND=false \
    PELORUS=false \
    NO_GAMEPAD=true \
    SELKIES_FILE_TRANSFERS="" \
    SELKIES_COMMAND_ENABLED=false \
    SELKIES_UI_SIDEBAR_SHOW_FILES=false \
    SELKIES_UI_SIDEBAR_SHOW_APPS=false
RUN test "${TARGETARCH}" = arm64 \
    && apt-get update \
    && apt-get upgrade -y \
    && apt-get install -y --no-install-recommends ca-certificates curl procps libqt6sql6-sqlite libqt6network6 \
    && curl --fail --location --retry 3 --connect-timeout 15 --max-time 180 \
       https://www.sleepfiles.com/OSCAR/2.0.1/oscar20_2.0.1-Debian13_arm64-Qt6.deb \
       -o /tmp/oscar.deb \
    && echo 'a19967d464dfb4ba46de5a283345be5bff1b5f6667c2f2412db088e857a7d564  /tmp/oscar.deb' | sha256sum -c - \
    && apt-get install -y --no-install-recommends /tmp/oscar.deb \
    && test "$(dpkg-query -W -f='${Version}' oscar20)" = 2.0.1-Debian13 \
    && test "$(dpkg-query -W -f='${Architecture}' oscar20)" = arm64 \
    && test -x /usr/bin/OSCAR20 \
    && ldd /usr/bin/OSCAR20 > /tmp/oscar-libraries.txt \
    && ! grep -q "not found" /tmp/oscar-libraries.txt \
    && mkdir -p /sdcard \
    && rm -f /tmp/oscar.deb \
    && rm -rf /var/lib/apt/lists/*

COPY container/autostart /defaults/autostart
COPY container/menu.xml /defaults/menu.xml
COPY --chmod=755 container/healthcheck /usr/local/bin/cpap-healthcheck
HEALTHCHECK --interval=30s --timeout=10s --start-period=90s --retries=3 CMD ["/usr/local/bin/cpap-healthcheck"]
EXPOSE 3000

ENV SELKIES_AUDIO_ENABLED=false \
    SELKIES_MICROPHONE_ENABLED=false \
    SELKIES_GAMEPAD_ENABLED=false

ARG APP_REVISION=uncommitted
LABEL org.opencontainers.image.title="CPAP monitor OSCAR" \
      org.opencontainers.image.version="2.0.1" \
      org.opencontainers.image.revision="${APP_REVISION}"

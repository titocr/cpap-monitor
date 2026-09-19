FROM ghcr.io/linuxserver/baseimage-kasmvnc@sha256:5ddd57bf6b120d35691ec278ff83b51dd855efeaa1c56da85142ba397e56b3da

ARG TARGETARCH
ARG APP_REVISION=uncommitted
LABEL org.opencontainers.image.title="CPAP monitor OSCAR" \
      org.opencontainers.image.version="2.0.1" \
      org.opencontainers.image.revision="${APP_REVISION}"

ENV START_DOCKER=false
RUN test "${TARGETARCH}" = arm64 \
    && apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl procps libqt6sql6-sqlite \
    && curl --fail --location --retry 3 --connect-timeout 15 --max-time 180 \
       https://www.sleepfiles.com/OSCAR/2.0.1/oscar20_2.0.1-Debian12_arm64-Qt6.deb \
       -o /tmp/oscar.deb \
    && echo '479c229f85df0bfe0ca9faa470695b029a3e8fe6c8c856f01e5e148fa381e332  /tmp/oscar.deb' | sha256sum -c - \
    && apt-get install -y --no-install-recommends /tmp/oscar.deb \
    && test "$(dpkg-query -W -f='${Version}' oscar20)" = 2.0.1-Debian12 \
    && test "$(dpkg-query -W -f='${Architecture}' oscar20)" = arm64 \
    && test -x /usr/bin/OSCAR20 \
    && mkdir -p /sdcard \
    && rm -f /tmp/oscar.deb \
    && rm -rf /var/lib/apt/lists/*

COPY container/autostart /defaults/autostart
COPY container/menu.xml /defaults/menu.xml
COPY --chmod=755 container/healthcheck /usr/local/bin/cpap-healthcheck
HEALTHCHECK --interval=30s --timeout=10s --start-period=90s --retries=3 CMD ["/usr/local/bin/cpap-healthcheck"]
EXPOSE 3000

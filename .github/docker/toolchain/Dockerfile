# Toolchain image derived from the shared base. Parameters come from images.json.
ARG BASE_IMAGE
FROM ${BASE_IMAGE}

ARG TOOLCHAIN_URL=
ARG TOOLCHAIN_DEST=/opt
ARG TOOLCHAIN_STRIP=0
ARG TOOLCHAIN_SHA256=
ARG TOOLCHAIN_BIN=
ARG COMPILER=
ARG APT_PACKAGES=
ARG PIP_PACKAGES=
ARG EXTRA=
ARG RTT_CC_VALUE=gcc
ARG RTT_CC_PREFIX_VALUE=

COPY install.sh /opt/rtt-ci/install-toolchain.sh
RUN bash /opt/rtt-ci/install-toolchain.sh && rm /opt/rtt-ci/install-toolchain.sh

ENV RTT_EXEC_PATH=${TOOLCHAIN_BIN}

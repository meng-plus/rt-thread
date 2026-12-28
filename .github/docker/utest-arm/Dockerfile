# CI image for the A9 utest jobs. Keep Ubuntu 22.04 so that QEMU stays at 6.2,
# the same version used by .github/workflows/utest_auto_run.yml.
FROM ubuntu:22.04

LABEL org.opencontainers.image.source="https://github.com/meng-plus/rt-thread"
LABEL org.opencontainers.image.description="RT-Thread A9 utest CI environment"

ARG TOOLCHAIN=gcc-arm-none-eabi-10-2020-q4-major
ARG TOOLCHAIN_URL=https://github.com/RT-Thread/toolchains-ci/releases/download/v1.3/gcc-arm-none-eabi-10-2020-q4-major-x86_64-linux.tar.bz2
ARG KCONFIGLIB_VERSION=14.1.0

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    RTT_EXEC_PATH=/opt/${TOOLCHAIN}/bin \
    RTT_CC_PREFIX=arm-none-eabi- \
    ENV_ROOT=/opt/rtt-env

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        bzip2 \
        ca-certificates \
        curl \
        device-tree-compiler \
        dosfstools \
        git \
        procps \
        python3 \
        python3-pip \
        qemu-system-arm \
        scons \
    && rm -rf /var/lib/apt/lists/* \
    && pip3 install --no-cache-dir "kconfiglib==${KCONFIGLIB_VERSION}" \
    && git config --system --add safe.directory '*'

RUN curl -fsSL --retry 3 -o /tmp/toolchain.tar.bz2 "${TOOLCHAIN_URL}" \
    && tar -xjf /tmp/toolchain.tar.bz2 -C /opt \
    && rm /tmp/toolchain.tar.bz2 \
    && "${RTT_EXEC_PATH}/arm-none-eabi-gcc" --version

# scons --pyconfig-silent clones the RT-Thread env repositories when the package
# index is missing. Pre-install the same layout so jobs do not fetch it at runtime.
RUN mkdir -p "${ENV_ROOT}/local_pkgs" "${ENV_ROOT}/packages" "${ENV_ROOT}/tools" \
    && git clone --depth 1 https://github.com/RT-Thread/packages.git "${ENV_ROOT}/packages/packages" \
    && git clone --depth 1 https://github.com/RT-Thread/env.git "${ENV_ROOT}/tools/scripts" \
    && git clone --depth 1 https://github.com/RT-Thread/sdk.git "${ENV_ROOT}/packages/sdk" \
    && rm -rf "${ENV_ROOT}/packages/packages/.git" "${ENV_ROOT}/tools/scripts/.git" "${ENV_ROOT}/packages/sdk/.git" \
    && printf 'source "$PKGS_DIR/packages/Kconfig"' > "${ENV_ROOT}/packages/Kconfig" \
    && touch "${ENV_ROOT}/tools/.config" \
    && cp "${ENV_ROOT}/tools/scripts/Kconfig" "${ENV_ROOT}/tools/" \
    && cp "${ENV_ROOT}/tools/scripts/env.sh" "${ENV_ROOT}/env.sh"

RUN scons --version \
    && qemu-system-arm --version \
    && python3 -c "import kconfiglib, defconfig" \
    && command -v mkfs.fat \
    && command -v pkill

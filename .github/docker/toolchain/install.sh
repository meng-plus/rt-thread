#!/bin/bash
set -euo pipefail

fetch()
{
    local url=$1 dest=$2 strip=${3:-0} sha=${4:-}
    local archive=/tmp/archive
    curl -fsSL --retry 5 --retry-delay 5 -o "$archive" "$url"
    if [ -n "$sha" ]; then
        echo "$sha  $archive" | sha256sum -c -
    fi
    mkdir -p "$dest"
    tar -xf "$archive" -C "$dest" --strip-components="$strip"
    rm -f "$archive"
}

if [ -n "${APT_PACKAGES:-}" ]; then
    apt-get update
    # shellcheck disable=SC2086
    apt-get install -y --no-install-recommends $APT_PACKAGES
    rm -rf /var/lib/apt/lists/*
fi

if [ -n "${PIP_PACKAGES:-}" ]; then
    # shellcheck disable=SC2086
    pip3 install --no-cache-dir $PIP_PACKAGES
    # shellcheck disable=SC2086
    "$ENV_ROOT/.venv/bin/python" -m pip install --no-cache-dir $PIP_PACKAGES
fi

if [ -n "${TOOLCHAIN_URL:-}" ]; then
    fetch "$TOOLCHAIN_URL" "$TOOLCHAIN_DEST" "$TOOLCHAIN_STRIP" "${TOOLCHAIN_SHA256:-}"
    "$TOOLCHAIN_BIN/$COMPILER" --version
fi

{
    echo "RTT_CC=${RTT_CC_VALUE:-gcc}"
    if [ -n "${RTT_CC_PREFIX_VALUE:-}" ]; then
        echo "RTT_CC_PREFIX=$RTT_CC_PREFIX_VALUE"
    fi
} > /opt/rtt-ci/toolchain.env

case "${EXTRA:-}" in
    "") ;;
    qemu-rh850)
        fetch https://github.com/linumiz/qemu-rh850/releases/download/rh850-v1.2.0/qemu-rh850-linux-x86_64.tar.gz \
            /opt/qemu-rh850 0 1e1d3d5d3a365ec24047e9128b11df09fdfddb2b385aa4c77dc45253aa448f6b
        /opt/qemu-rh850/bin/qemu-system-rh850 --version
        ln -s /opt/qemu-rh850/bin/qemu-system-rh850 /usr/local/bin/qemu-system-rh850
        ;;
    qemu-xuantie)
        fetch https://occ-oss-prod.oss-cn-hangzhou.aliyuncs.com/resource//1736318325160/Xuantie-qemu-x86_64-Ubuntu-20.04-V5.0.5-B20250108-0335.tar.gz \
            /opt/qemu-xuantie
        cd /opt/qemu-xuantie
        dos2unix ./install/qemu_post_install_small.sh
        chmod +x ./install/qemu_post_install_small.sh
        ./install/qemu_post_install_small.sh
        qemu_bin=/opt/qemu-xuantie/install/bin/qemu-system-riscv64
        for lib in $(ldd "$qemu_bin" | awk '/not found/ {print $1}'); do
            base_lib=$(echo "$lib" | sed -E 's/\.so.*/.so/')
            ln -s "/usr/lib/x86_64-linux-gnu/$base_lib" "/usr/lib/x86_64-linux-gnu/$lib"
        done
        "$qemu_bin" --version
        ;;
    *)
        echo "Unknown EXTRA: $EXTRA" >&2
        exit 1
        ;;
esac

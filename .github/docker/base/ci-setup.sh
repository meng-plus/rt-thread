#!/bin/bash
# Export the per-job RT-Thread build variables of this image to GITHUB_ENV.
set -e
if [ ! -e "$HOME/.env" ]; then
    ln -s "$ENV_ROOT" "$HOME/.env"
fi
{
    echo "RTT_ROOT=$GITHUB_WORKSPACE"
    cat /opt/rtt-ci/toolchain.env
} >> "$GITHUB_ENV"

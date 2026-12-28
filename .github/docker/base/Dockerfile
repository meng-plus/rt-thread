# Shared base for the RT-Thread CI build and test images.
# Ubuntu 22.04 keeps QEMU at 6.2, which the utest jobs rely on.
FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    ENV_ROOT=/opt/rtt-env \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PIP_ROOT_USER_ACTION=ignore

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        bzip2 \
        ca-certificates \
        cppcheck \
        curl \
        device-tree-compiler \
        dosfstools \
        file \
        git \
        jq \
        pkg-config \
        procps \
        python-is-python3 \
        python3 \
        python3-pip \
        python3-venv \
        sudo \
        unzip \
        wget \
        xz-utils \
        zip \
    && rm -rf /var/lib/apt/lists/* \
    && git config --system --add safe.directory '*' \
    && git config --system http.postBuffer 524288000

COPY requirements.txt constraints.txt /opt/rtt-ci/
# The pip shipped with Ubuntu 22.04 cannot install some current packages such as esptool.
RUN pip3 install --no-cache-dir --upgrade pip setuptools wheel \
    && python3 -m pip install --no-cache-dir -r /opt/rtt-ci/requirements.txt -c /opt/rtt-ci/constraints.txt

# RT-Thread Env, laid out like touch_env.sh does.
RUN mkdir -p "$ENV_ROOT/local_pkgs" "$ENV_ROOT/packages" "$ENV_ROOT/tools" \
    && git clone --depth 1 https://github.com/RT-Thread/packages.git "$ENV_ROOT/packages/packages" \
    && git clone --depth 1 https://github.com/RT-Thread/sdk.git "$ENV_ROOT/packages/sdk" \
    && git clone --depth 1 https://github.com/RT-Thread/env.git "$ENV_ROOT/tools/scripts" \
    && echo 'source "$PKGS_DIR/packages/Kconfig"' > "$ENV_ROOT/packages/Kconfig" \
    && cp "$ENV_ROOT/tools/scripts/env.sh" "$ENV_ROOT/env.sh" \
    && python3 "$ENV_ROOT/tools/scripts/env_venv.py" \
        --venv "$ENV_ROOT/.venv" \
        --source "$ENV_ROOT/tools/scripts" \
        --activation-script "$ENV_ROOT/env.sh" \
    && "$ENV_ROOT/.venv/bin/python" -m pip install --no-cache-dir \
        -r /opt/rtt-ci/requirements.txt -c /opt/rtt-ci/constraints.txt \
    && rm -rf /root/.cache

# The pkgs wrapper hard-codes ~/.env, and GitHub container jobs use /github/home.
RUN mkdir -p /github/home \
    && ln -s "$ENV_ROOT" /github/home/.env \
    && ln -s "$ENV_ROOT" /root/.env

COPY env.sh env-path.sh ci-setup.sh /opt/rtt-ci/
RUN echo "RTT_CC=gcc" > /opt/rtt-ci/toolchain.env

RUN scons --version && python -c "import kconfiglib, yaml, requests, tqdm, toml" \
    && bash -c '. /opt/rtt-ci/env.sh && command -v pkgs'

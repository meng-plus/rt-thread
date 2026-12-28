# Image for the code checking and documentation workflows.
FROM ubuntu:22.04

ARG CPPCHECK_VERSION=2.23.1
ARG GH_VERSION=2.108.0

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PIP_ROOT_USER_ACTION=ignore

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        doxygen \
        git \
        graphviz \
        jq \
        python-is-python3 \
        python3 \
        python3-pip \
    && rm -rf /var/lib/apt/lists/* \
    && git config --system --add safe.directory '*'

COPY requirements-format.txt /tmp/requirements-format.txt
RUN pip3 install --no-cache-dir -r /tmp/requirements-format.txt click PyYAML \
    && rm /tmp/requirements-format.txt

RUN apt-get update \
    && apt-get install -y --no-install-recommends g++ make \
    && git clone --depth 1 --branch "$CPPCHECK_VERSION" https://github.com/danmar/cppcheck.git /tmp/cppcheck \
    && make -C /tmp/cppcheck FILESDIR=/usr/local/share/Cppcheck -j"$(nproc)" \
    && make -C /tmp/cppcheck install FILESDIR=/usr/local/share/Cppcheck \
    && rm -rf /tmp/cppcheck \
    && apt-mark manual libstdc++6 \
    && apt-get purge -y g++ make \
    && apt-get autoremove -y \
    && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL --retry 5 -o /tmp/gh.tar.gz \
        "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_amd64.tar.gz" \
    && tar -xzf /tmp/gh.tar.gz -C /usr/local --strip-components=1 "gh_${GH_VERSION}_linux_amd64/bin/gh" \
    && rm /tmp/gh.tar.gz

RUN cppcheck --version && clang-format --version && doxygen --version && gh --version

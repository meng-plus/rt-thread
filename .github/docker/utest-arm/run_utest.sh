#!/bin/bash
# A9 subset of the build, QEMU and monitor steps in .github/workflows/utest_auto_run.yml.
# Shared by the container jobs and the baseline job so both run the same logic.

set -e

: "${TEST_BSP_ROOT:?}"
: "${TEST_CONFIG_FILE:?}"
: "${RTT_EXEC_PATH:?}"
UTEST_CONFIG_ROOT="${UTEST_CONFIG_ROOT:-.github/utest/configs}"
LOG_FILE="qemu_output_arm.log"
MONITOR_TIMEOUT_MIN=20

as_root()
{
    if [ "$(id -u)" -eq 0 ]; then
        "$@"
    else
        sudo "$@"
    fi
}

prepare_cpp11()
{
    local inc
    inc="$(dirname "$RTT_EXEC_PATH")/arm-none-eabi/include"
    as_root rm -f "$inc/c++/10.2.1/thread" "$inc/c++/10.2.1/mutex" \
        "$inc/c++/10.2.1/condition_variable" "$inc/c++/10.2.1/future" "$inc/pthread.h"
    as_root truncate -s 0 "$inc/sys/_pthreadtypes.h"
    sed -i 's/-fno-exceptions/ /g' "$TEST_BSP_ROOT/rtconfig.py"
}

build_bsp()
{
    if [ "$TEST_CONFIG_FILE" == "cpp11/cpp11.cfg" ]; then
        prepare_cpp11
    fi

    if [ "${TEST_SMP:-}" == "smp" ]; then
        cat "$UTEST_CONFIG_ROOT/smp/smp.cfg" >> "$TEST_BSP_ROOT/.config"
        echo >> "$TEST_BSP_ROOT/.config"
    fi

    echo CONFIG_RT_USING_UTESTCASES=y >> "$TEST_BSP_ROOT/.config"
    cat "$UTEST_CONFIG_ROOT/$TEST_CONFIG_FILE" >> "$TEST_BSP_ROOT/.config"
    echo >> "$TEST_BSP_ROOT/.config"

    scons --pyconfig-silent -C "$TEST_BSP_ROOT"
    if [ "$TEST_CONFIG_FILE" == "components/dlmodule.cfg" ]; then
        grep -q '^#define RT_UTEST_DLMODULE' "$TEST_BSP_ROOT/rtconfig.h"
        python3 tools/ci/test_run_dlmodule_qemu.py
    fi
    scons -j"$(nproc)" --strict -C "$TEST_BSP_ROOT"
}

run_qemu()
{
    dd if=/dev/zero of="$TEST_BSP_ROOT/sd.bin" bs=1024 count=65536
    mkfs.fat "$TEST_BSP_ROOT/sd.bin"

    if [ "$TEST_CONFIG_FILE" == "components/dlmodule.cfg" ]; then
        python3 tools/ci/run_dlmodule_qemu.py --kernel "$TEST_BSP_ROOT/rtthread.bin" \
            --disk "$TEST_BSP_ROOT/sd.bin" --log "$LOG_FILE"
    else
        qemu-system-arm \
            -nographic \
            -M vexpress-a9 \
            -kernel "$TEST_BSP_ROOT/rtthread.bin" \
            -sd "$TEST_BSP_ROOT/sd.bin" \
            > "$LOG_FILE" 2>&1 &
        disown $!
    fi
}

monitor_log()
{
    local status

    if [ ! -f "$LOG_FILE" ]; then
        echo "Error: QEMU log file $LOG_FILE was not created."
        exit 1
    fi

    echo "Monitoring the QEMU log for at most ${MONITOR_TIMEOUT_MIN} minutes"
    set +e
    timeout "${MONITOR_TIMEOUT_MIN}m" bash -c '
        failed=false
        errors=""
        tail -n +1 -f "$1" | while IFS= read -r line; do
            echo "$line"
            if [[ "$line" == *"[  FAILED  ] [ result   ]"* ]]; then
                errors="${errors}${line}"$'"'"'\n'"'"'
                failed=true
            fi
            if [[ "${line,,}" == *"assertion failed"* || "${line,,}" == *"assert failed"* ]]; then
                echo "Error: Assertion failure detected in QEMU log."
                exit 1
            fi
            if [[ "$line" == *"[==========] [ utest    ] all loops finished"* ]]; then
                if [ "$failed" == "true" ]; then
                    echo "Error: Failures detected in logs:"
                    echo "$errors"
                    exit 1
                fi
                echo "Utest run completed."
                exit 0
            fi
        done
    ' bash "$LOG_FILE"
    status=$?
    set -e

    if [ "$status" -eq 124 ]; then
        echo "Error: Utest run timed out after ${MONITOR_TIMEOUT_MIN} minutes."
    fi
    pkill -f "qemu-system-arm.*${TEST_BSP_ROOT}/rtthread.bin" || true
    exit "$status"
}

collect_results()
{
    local out="$1"
    : > "$out"
    if [ -f "$LOG_FILE" ]; then
        tr -d '\r' < "$LOG_FILE" \
            | sed 's/\x1b\[[0-9;]*m//g' \
            | grep -oE '\[  (PASSED|FAILED)  \] \[ result   \] .*' \
            | sort > "$out" || true
    fi
}

case "${1:-}" in
    build) build_bsp ;;
    qemu) run_qemu ;;
    monitor) monitor_log ;;
    results) collect_results "${2:?}" ;;
    *)
        echo "Usage: $0 {build|qemu|monitor|results <file>}"
        exit 2
        ;;
esac

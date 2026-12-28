# shellcheck shell=sh
# Activate the preinstalled RT-Thread Env venv without resetting RTT_EXEC_PATH,
# which the upstream env.sh overrides with /usr/bin.
if [ ! -e "$HOME/.env" ]; then
    ln -s "$ENV_ROOT" "$HOME/.env"
fi
. "$ENV_ROOT/.venv/bin/activate"
export PATH="$ENV_ROOT/tools/scripts:$PATH"

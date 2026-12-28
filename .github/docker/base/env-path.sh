# shellcheck shell=sh
# Put the RT-Thread Env scripts on PATH while keeping the system Python.
if [ ! -e "$HOME/.env" ]; then
    ln -s "$ENV_ROOT" "$HOME/.env"
fi
export PATH="$ENV_ROOT/tools/scripts:$PATH"

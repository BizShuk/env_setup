#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os ubuntu "cpu.ubuntu.sh"

echo "處理器資訊 (CPU Information)"

arch=$(uname -m)
model=""
logical_cores=""
physical_cores=""
freq=""

if command -v lscpu >/dev/null 2>&1; then
    model=$(lscpu | grep -i "Model name:" | sed 's/Model name:[[:space:]]*//' || true)
    logical_cores=$(lscpu | grep -E "^CPU\(s\):" | awk '{print $2}' || true)
    sockets=$(lscpu | grep -i "Socket(s):" | awk '{print $2}' || true)
    cores_per_socket=$(lscpu | grep -i "Core(s) per socket:" | awk '{print $4}' || true)
    if [ -n "$sockets" ] && [ -n "$cores_per_socket" ]; then
        physical_cores=$(( sockets * cores_per_socket ))
    fi
    freq_mhz=$(lscpu | grep -i "CPU max MHz:" | awk '{print $4}' || true)
    if [ -z "$freq_mhz" ]; then
        freq_mhz=$(lscpu | grep -i "CPU MHz:" | awk '{print $3}' || true)
    fi
    if [ -n "$freq_mhz" ]; then
        freq="${freq_mhz} MHz"
    fi
fi

if [ -z "$model" ] && [ -f /proc/cpuinfo ]; then
    model=$(grep -m 1 -E "^(model name|Model)" /proc/cpuinfo | cut -d: -f2 | sed 's/^[[:space:]]*//' || true)
    if [ -z "$logical_cores" ]; then
        logical_cores=$(grep -c "^processor" /proc/cpuinfo || true)
    fi
    if [ -z "$freq" ]; then
        freq_mhz=$(grep -m 1 -i "cpu MHz" /proc/cpuinfo | cut -d: -f2 | sed 's/^[[:space:]]*//' || true)
        if [ -n "$freq_mhz" ]; then
            freq="${freq_mhz} MHz"
        fi
    fi
fi

echo "- Model: ${model:-unknown}"
echo "- Architecture: ${arch}"
if [ -n "$physical_cores" ]; then
    echo "- Physical Cores: ${physical_cores}"
fi
if [ -n "$logical_cores" ]; then
    echo "- Logical Cores: ${logical_cores}"
fi
if [ -n "$freq" ]; then
    echo "- Frequency: ${freq}"
else
    echo "- Frequency: unknown"
fi

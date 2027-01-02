#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os mac "cpu.mac.sh"

echo "處理器資訊 (CPU Information)"

brand=$(sysctl -n machdep.cpu.brand_string 2>/dev/null || true)
hw_model=$(sysctl -n hw.model 2>/dev/null || true)
arch=$(uname -m)
physical_cores=$(sysctl -n hw.physicalcpu 2>/dev/null || true)
logical_cores=$(sysctl -n hw.logicalcpu 2>/dev/null || true)
freq_hz=$(sysctl -n hw.cpufrequency 2>/dev/null || sysctl -n hw.cpufrequency_max 2>/dev/null || true)

model="${brand:-${hw_model:-unknown}}"
if [ -n "$hw_model" ] && [ "$hw_model" != "$model" ]; then
    model="${model} (${hw_model})"
fi

echo "- Model: ${model}"
echo "- Architecture: ${arch}"
if [ -n "$physical_cores" ]; then
    echo "- Physical Cores: ${physical_cores}"
fi
if [ -n "$logical_cores" ]; then
    echo "- Logical Cores: ${logical_cores}"
fi

if [ -n "$freq_hz" ] && [ "$freq_hz" -gt 0 ] 2>/dev/null; then
    freq_ghz=$(awk "BEGIN {printf \"%.2f GHz\", ${freq_hz} / 1000000000}")
    echo "- Frequency: ${freq_ghz}"
else
    echo "- Frequency: Dynamic / N/A (Apple Silicon)"
fi

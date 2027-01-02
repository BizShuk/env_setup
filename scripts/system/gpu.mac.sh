#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os mac "gpu.mac.sh"

echo "顯示卡 (GPU)"

profiler_out=$(system_profiler SPDisplaysDataType 2>/dev/null || true)

if [ -n "$profiler_out" ]; then
    echo "$profiler_out" | awk '
    /Chipset Model:/ { sub(/.*Chipset Model:[[:space:]]*/, ""); chipset=$0 }
    /Total Number of Cores:/ { sub(/.*Total Number of Cores:[[:space:]]*/, ""); cores=$0 }
    /Vendor:/ { sub(/.*Vendor:[[:space:]]*/, ""); vendor=$0 }
    /Metal Support:/ { sub(/.*Metal Support:[[:space:]]*/, ""); metal=$0 }
    /VRAM/ { sub(/.*VRAM[^:]*:[[:space:]]*/, ""); vram=$0 }
    END {
        model = (chipset != "" ? chipset : "unknown")
        printf "- GPU Model: %s\n", model
        if (vendor != "") printf "- Vendor: %s\n", vendor
        if (cores != "")  printf "- Cores: %s\n", cores
        if (vram != "")   printf "- VRAM: %s\n", vram
        else if (model ~ /^Apple/) printf "- VRAM: Unified Memory\n"
        if (metal != "")  printf "- Metal Support: %s\n", metal
    }'
else
    echo "- GPU Model: unknown"
fi

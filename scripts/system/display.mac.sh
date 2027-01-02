#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
[ -f "${REPO_DIR}/config/bash/settings.sh" ] && source "${REPO_DIR}/config/bash/settings.sh"
require_os mac "display.mac.sh"

echo "顯示器 (Display)"

profiler_out=$(system_profiler SPDisplaysDataType 2>/dev/null || true)

if [ -n "$profiler_out" ]; then
    echo "$profiler_out" | awk '
    /Displays:/ { in_displays = 1; next }
    in_displays {
        if ($0 ~ /^[[:space:]]{8}[A-Za-z0-9]/) {
            if (disp_name != "") {
                printf "- Display: %s\n", disp_name
                printf "    Resolution: %s\n", (res != "" ? res : "unknown")
                printf "    Connection: %s\n", (conn != "" ? conn : "N/A")
                if (disp_type != "") printf "    Type: %s\n", disp_type
                count++
            }
            disp_name = $0
            sub(/^[[:space:]]*/, "", disp_name)
            sub(/:$/, "", disp_name)
            res = ""
            conn = ""
            disp_type = ""
        }
        if ($0 ~ /Resolution:/) { sub(/.*Resolution:[[:space:]]*/, ""); res = $0 }
        if ($0 ~ /Connection Type:/) { sub(/.*Connection Type:[[:space:]]*/, ""); conn = $0 }
        if ($0 ~ /Display Type:/) { sub(/.*Display Type:[[:space:]]*/, ""); disp_type = $0 }
    }
    END {
        if (disp_name != "") {
            printf "- Display: %s\n", disp_name
            printf "    Resolution: %s\n", (res != "" ? res : "unknown")
            printf "    Connection: %s\n", (conn != "" ? conn : "N/A")
            if (disp_type != "") printf "    Type: %s\n", disp_type
            count++
        }
        if (count == 0) {
            print "未偵測到顯示器 (No displays detected)"
        }
    }'
else
    echo "未偵測到顯示器 (No displays detected)"
fi

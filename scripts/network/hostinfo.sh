#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"

if [ -f "${REPO_DIR}/config/bash/settings.sh" ]; then
    # shellcheck source=/dev/null
    source "${REPO_DIR}/config/bash/settings.sh"
fi

OS="${OS:-$(uname -s | tr '[:upper:]' '[:lower:]')}"

show_help() {
    cat << 'EOF'
使用方式: hostinfo <target> [選項]

探測目標主機的 DNS、ARP/MAC、延遲、開放埠口、服務版本、HTTP/TLS 與 Whois 資訊

引數:
  target                目標主機 IP 位址或網域名稱 (例如: 192.168.1.10, server.local, example.com)

選項:
  -p, --ports <spec>    指定掃描埠口範圍 (例如: 22,80,443 或 1-1024；預設為 nmap top 1000)
  -a, --all-ports       掃描全部 1-65535 TCP 埠口 (-p-)
  -f, --fast            快速掃描常見 Top 100 埠口 (-F)
      --udp             額外掃描 Top 50 UDP 埠口 (需 root 權限)
      --os              啟用作業系統指紋偵測 (需 root 權限)
      --no-http         略過 HTTP / TLS 憑證探測
  -o, --output <file>   將探測結果另存至指定檔案
  -h, --help            顯示此說明訊息
EOF
}

target=""
port_mode="default"
custom_ports=""
enable_udp=0
enable_os=0
enable_http=1
output_file=""

while [ $# -gt 0 ]; do
    case "$1" in
        -h|--help)
            show_help
            exit 0
            ;;
        -p|--ports)
            if [ $# -lt 2 ]; then
                echo "錯誤: -p/--ports 需要指定埠口範圍" >&2
                exit 1
            fi
            port_mode="custom"
            custom_ports="$2"
            shift 2
            ;;
        -a|--all-ports)
            port_mode="all"
            shift
            ;;
        -f|--fast)
            port_mode="fast"
            shift
            ;;
        --udp)
            enable_udp=1
            shift
            ;;
        --os)
            enable_os=1
            shift
            ;;
        --no-http)
            enable_http=0
            shift
            ;;
        -o|--output)
            if [ $# -lt 2 ]; then
                echo "錯誤: -o/--output 需要指定檔案路徑" >&2
                exit 1
            fi
            output_file="$2"
            shift 2
            ;;
        -*)
            echo "錯誤: 未知選項 $1" >&2
            show_help >&2
            exit 1
            ;;
        *)
            if [ -z "$target" ]; then
                target="$1"
            else
                echo "錯誤: 僅接受單一 target 引數 (多餘引數: $1)" >&2
                exit 1
            fi
            shift
            ;;
    esac
done

if [ -z "$target" ]; then
    echo "錯誤: 請指定目標主機 (target)" >&2
    show_help >&2
    exit 1
fi

is_ipv4() {
    local ip="$1"
    local a b c d
    [[ "$ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]] || return 1
    IFS='.' read -r a b c d <<< "$ip"
    [ "$a" -le 255 ] && [ "$b" -le 255 ] && [ "$c" -le 255 ] && [ "$d" -le 255 ]
}

is_private_or_local_ipv4() {
    local ip="$1"
    local a b c d
    is_ipv4 "$ip" || return 1
    IFS='.' read -r a b c d <<< "$ip"
    [ "$a" -eq 10 ] && return 0
    [ "$a" -eq 127 ] && return 0
    [ "$a" -eq 169 ] && [ "$b" -eq 254 ] && return 0
    [ "$a" -eq 172 ] && [ "$b" -ge 16 ] && [ "$b" -le 31 ] && return 0
    [ "$a" -eq 192 ] && [ "$b" -eq 168 ] && return 0
    [ "$a" -eq 100 ] && [ "$b" -ge 64 ] && [ "$b" -le 127 ] && return 0
    return 1
}

resolve_target_ip() {
    local host="$1"
    local resolved=""

    if is_ipv4 "$host"; then
        echo "$host"
        return 0
    fi

    if command -v dig >/dev/null 2>&1; then
        resolved="$(dig +short A "$host" 2>/dev/null | grep -E '^([0-9]{1,3}\.){3}[0-9]{1,3}$' | head -n 1 || true)"
    fi

    if [ -z "$resolved" ] && [ "$OS" = "darwin" ] && command -v dscacheutil >/dev/null 2>&1; then
        resolved="$(dscacheutil -q host -a name "$host" 2>/dev/null | awk '/ip_address:/ {print $2; exit}' || true)"
    fi

    if [ -z "$resolved" ] && command -v getent >/dev/null 2>&1; then
        resolved="$(getent ahostsv4 "$host" 2>/dev/null | awk '{print $1; exit}' || true)"
    fi

    if [ -z "$resolved" ] && command -v python3 >/dev/null 2>&1; then
        resolved="$(python3 -c 'import socket,sys; print(socket.gethostbyname(sys.argv[1]))' "$host" 2>/dev/null || true)"
    fi

    echo "$resolved"
}

reverse_dns() {
    local ip="$1"
    if [ -z "$ip" ]; then
        return 0
    fi
    if command -v dig >/dev/null 2>&1; then
        dig +short -x "$ip" 2>/dev/null | sed 's/\.$//' | paste -sd ',' - || true
    fi
}

lookup_arp_info() {
    local ip="$1"
    [ -z "$ip" ] && return 0
    if command -v arp >/dev/null 2>&1; then
        arp -n "$ip" 2>/dev/null | grep -v "no entry" | grep -v "incomplete" | head -n 3 || true
    elif command -v ip >/dev/null 2>&1; then
        ip neigh show "$ip" 2>/dev/null | head -n 3 || true
    fi
}

probe_ping() {
    local ip="$1"
    local ping_out=""
    if ! command -v ping >/dev/null 2>&1; then
        echo "ping 不可用"
        return 0
    fi
    if [ "$OS" = "darwin" ]; then
        ping_out="$(ping -c 3 -W 1000 "$ip" 2>&1 || true)"
    else
        ping_out="$(ping -c 3 -W 1 "$ip" 2>&1 || true)"
    fi
    echo "$ping_out" | grep -E 'packets transmitted|round-trip|rtt min' || echo "無法連線或封鎖 ICMP (Unreachable / ICMP blocked)"
}

probe_http_port() {
    local host="$1"
    local ip="$2"
    local port="$3"
    local scheme="$4"
    local url="${scheme}://${host}:${port}/"

    if command -v curl >/dev/null 2>&1; then
        local headers status server location
        headers="$(curl -skI --max-time 4 --resolve "${host}:${port}:${ip}" "$url" 2>/dev/null | tr -d '\r' || true)"
        if [ -n "$headers" ]; then
            status="$(echo "$headers" | awk 'NR==1 {print}')"
            server="$(echo "$headers" | awk 'tolower($1)=="server:" {sub(/^[^:]+:[[:space:]]*/, ""); print; exit}')"
            location="$(echo "$headers" | awk 'tolower($1)=="location:" {sub(/^[^:]+:[[:space:]]*/, ""); print; exit}')"
            printf "  [%s %s:%s] Status: %s" "$scheme" "$host" "$port" "${status:-N/A}"
            [ -n "$server" ] && printf " | Server: %s" "$server"
            [ -n "$location" ] && printf " | Location: %s" "$location"
            printf "\n"
        fi
    fi

    if [ "$scheme" = "https" ] && command -v openssl >/dev/null 2>&1; then
        local cert_info
        cert_info="$(echo | openssl s_client -connect "${ip}:${port}" -servername "$host" 2>/dev/null | openssl x509 -noout -subject -issuer -dates 2>/dev/null || true)"
        if [ -n "$cert_info" ]; then
            echo "    TLS Certificate:"
            echo "$cert_info" | sed 's/^/      /'
        fi
    fi
}

probe_whois_summary() {
    local target_val="$1"
    if ! command -v whois >/dev/null 2>&1; then
        return 0
    fi
    local raw
    raw="$(whois "$target_val" 2>/dev/null || true)"
    if [ -n "$raw" ]; then
        echo "$raw" | grep -iE '^(NetRange|CIDR|NetName|OrgName|Organization|Country|OriginAS|Registrar|Creation Date|Registry Expiry Date):' | head -n 15 || true
    fi
}

run_scan() {
    local resolved_ip ptr_name arp_info
    resolved_ip="$(resolve_target_ip "$target")"
    local scan_target="${resolved_ip:-$target}"

    echo "============================================================"
    echo "目標主機資訊報告 (Target Host Report): ${target}"
    echo "掃描時間 (Timestamp): $(date '+%Y-%m-%d %H:%M:%S %z')"
    echo "============================================================"
    echo ""
    echo "[1] 基本與 DNS 解析 (Basic & DNS Resolution)"
    echo "  Target:       ${target}"
    echo "  Resolved IP:  ${resolved_ip:-(無法解析 / Unresolved)}"
    if [ -n "$resolved_ip" ]; then
        ptr_name="$(reverse_dns "$resolved_ip")"
        echo "  Reverse PTR:  ${ptr_name:-(無 PTR 紀錄 / None)}"
        if command -v dig >/dev/null 2>&1 && ! is_ipv4 "$target"; then
            local all_ips
            all_ips="$(dig +short A "$target" 2>/dev/null | paste -sd ',' - || true)"
            [ -n "$all_ips" ] && echo "  DNS A Record: ${all_ips}"
            local aaaa_ips
            aaaa_ips="$(dig +short AAAA "$target" 2>/dev/null | paste -sd ',' - || true)"
            [ -n "$aaaa_ips" ] && echo "  DNS AAAA:     ${aaaa_ips}"
        fi
        arp_info="$(lookup_arp_info "$resolved_ip")"
        if [ -n "$arp_info" ]; then
            echo "  ARP / MAC:"
            echo "$arp_info" | sed 's/^/    /'
        fi
    fi

    echo ""
    echo "[2] 連通性與延遲 (Reachability & Latency)"
    probe_ping "$scan_target" | sed 's/^/  /'

    echo ""
    echo "[3] 開放埠口與服務偵測 (Open Ports & Services)"
    local open_ports_list=""
    local tls_ports_list=""
    local http_ports_list=""

    if command -v nmap >/dev/null 2>&1; then
        local discover_args=(-Pn -T4 --max-retries 1 --min-rate 200 --open)
        case "$port_mode" in
            custom) discover_args+=(-p "$custom_ports") ;;
            all)    discover_args+=(-p-) ;;
            fast)   discover_args+=(-F) ;;
        esac

        if [ "$enable_udp" -eq 1 ]; then
            if [ "$(id -u)" -eq 0 ]; then
                discover_args+=(-sU -sT --top-ports 50)
            else
                echo "  ⚠️ --udp 需要 root 權限，已略過 UDP 掃描 (Skipping UDP scan: requires root)"
            fi
        fi

        local discover_raw open_tcp_ports open_udp_ports
        discover_raw="$(nmap "${discover_args[@]}" "$scan_target" 2>&1 || true)"
        open_tcp_ports="$(echo "$discover_raw" | awk '/^[0-9]+\/tcp[[:space:]]+open/ {sub(/\/tcp.*/, "", $1); print $1}' | paste -sd ',' - || true)"
        open_udp_ports="$(echo "$discover_raw" | awk '/^[0-9]+\/udp[[:space:]]+open/ {sub(/\/udp.*/, "", $1); print $1}' | paste -sd ',' - || true)"

        local nmap_raw=""
        if [ -n "$open_tcp_ports" ] || [ -n "$open_udp_ports" ]; then
            local svc_args=(-Pn -sV --version-intensity 5 --reason -T4)
            local port_spec=""
            if [ -n "$open_tcp_ports" ] && [ -n "$open_udp_ports" ]; then
                svc_args+=(-sU -sT)
                port_spec="T:${open_tcp_ports},U:${open_udp_ports}"
            elif [ -n "$open_udp_ports" ]; then
                svc_args+=(-sU)
                port_spec="${open_udp_ports}"
            else
                port_spec="${open_tcp_ports}"
            fi
            svc_args+=(-p "$port_spec")

            if [ "$enable_os" -eq 1 ]; then
                if [ "$(id -u)" -eq 0 ]; then
                    svc_args+=(-O)
                else
                    echo "  ⚠️ --os 需要 root 權限，已略過作業系統偵測 (Skipping OS detection: requires root)"
                fi
            fi

            nmap_raw="$(nmap "${svc_args[@]}" "$scan_target" 2>&1 || true)"
            echo "$nmap_raw" | sed 's/^/  /'
        else
            echo "$discover_raw" | sed 's/^/  /'
            nmap_raw="$discover_raw"
        fi

        while IFS= read -r line; do
            local port_proto svc
            port_proto="$(echo "$line" | awk '{print $1}')"
            svc="$(echo "$line" | awk '{print $3}')"
            local port_num="${port_proto%/*}"
            [[ "$port_num" =~ ^[0-9]+$ ]] || continue
            open_ports_list+="${port_num} "
            case "$svc" in
                *https*|*ssl*)
                    tls_ports_list+="${port_num} "
                    ;;
                *http*)
                    http_ports_list+="${port_num} "
                    ;;
            esac
            if [[ "$port_num" =~ ^(443|8443)$ ]] && [[ " $tls_ports_list " != *" $port_num "* ]]; then
                tls_ports_list+="${port_num} "
            elif [[ "$port_num" =~ ^(80|3000|5000|8000|8080|9000|9090)$ ]] && [[ " $http_ports_list " != *" $port_num "* ]] && [[ " $tls_ports_list " != *" $port_num "* ]]; then
                http_ports_list+="${port_num} "
            fi
        done < <(echo "$nmap_raw" | grep -E '^[0-9]+/(tcp|udp)[[:space:]]+open[[:space:]]' || true)
    elif command -v nc >/dev/null 2>&1; then
        echo "  未找到 nmap，改用 nc 探測常見埠口 (Fallback to nc common ports):"
        local common_ports=(21 22 23 25 53 80 110 143 443 445 548 631 993 995 1433 1883 3000 3306 3389 5000 5432 5900 6379 8000 8080 8443 9000 9090 27017)
        for p in "${common_ports[@]}"; do
            if nc -z -w 1 "$scan_target" "$p" >/dev/null 2>&1; then
                printf "  %s/tcp\topen\n" "$p"
                open_ports_list+="${p} "
                if [ "$p" -eq 443 ] || [ "$p" -eq 8443 ]; then
                    tls_ports_list+="${p} "
                elif [[ "$p" =~ ^(80|3000|5000|8000|8080|9000|9090)$ ]]; then
                    http_ports_list+="${p} "
                fi
            fi
        done
    else
        echo "  錯誤: 找不到 nmap 或 nc，無法掃描埠口" >&2
    fi

    if [ "$enable_http" -eq 1 ] && { [ -n "$http_ports_list" ] || [ -n "$tls_ports_list" ]; }; then
        echo ""
        echo "[4] Web / TLS 服務探測 (HTTP & TLS Info)"
        for p in $http_ports_list; do
            probe_http_port "$target" "$scan_target" "$p" "http"
        done
        for p in $tls_ports_list; do
            probe_http_port "$target" "$scan_target" "$p" "https"
        done
    fi

    if [ -n "$resolved_ip" ] && ! is_private_or_local_ipv4 "$resolved_ip"; then
        local whois_summary
        whois_summary="$(probe_whois_summary "$resolved_ip")"
        if [ -n "$whois_summary" ]; then
            echo ""
            echo "[5] Whois 公網歸屬摘要 (Whois Summary)"
            echo "$whois_summary" | sed 's/^/  /'
        fi
    fi

    echo ""
    echo "掃描完成。(Scan completed.)"
}

if [ -n "$output_file" ]; then
    mkdir -p "$(dirname "$output_file")"
    run_scan | tee "$output_file"
    echo "結果已儲存至: ${output_file}"
else
    run_scan
fi

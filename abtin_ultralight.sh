#!/data/data/com.termux/files/usr/bin/bash

clear
echo "==============================="
echo " ABTIN CDN IP SCANNER - ULTRA"
echo "==============================="
echo

# Requirements
for cmd in curl awk; do
    command -v $cmd >/dev/null 2>&1 || {
        echo "❌ $cmd not installed"
        exit 1
    }
done

declare -A CDNS
CDNS[1]="speed.cloudflare.com"
CDNS[2]="global.fastly.net"

echo "1) Cloudflare"
echo "2) Fastly"
read -p "Select CDN: " C

HOST=${CDNS[$C]}
[[ -z "$HOST" ]] && exit 1

# Very common + fast ranges
CIDRS=(
"104.16.0.0/13"
"104.24.0.0/14"
"172.64.0.0/13"
"151.101.0.0/16"
)

read -p "IPs per range (recommended 2): " COUNT
FILE_KB=50

> ultra_result.txt

test_ip() {
    local ip=$1
    out=$(curl -o /dev/null -s \
        --connect-timeout 3 --max-time 8 \
        --resolve "$HOST:443:$ip" \
        -w "%{time_connect} %{speed_download}" \
        "https://$HOST/__down?bytes=$((FILE_KB*1024))")

    t=$(awk '{print $1}' <<< "$out")
    s=$(awk '{print $2}' <<< "$out")
    [[ "$t" == "0" || "$s" == "0" ]] && return

    ms=$(awk "BEGIN{printf \"%.1f\",$t*1000}")
    kbps=$(awk "BEGIN{printf \"%.1f\",$s/1024}")

    echo "$ms $kbps $ip" >> ultra_result.txt
    echo "OK $ip → $ms ms | $kbps KB/s"
}

for cidr in "${CIDRS[@]}"; do
    prefix=${cidr#*/}
    base=${cidr%/*}
    total=$((1 << (32-prefix)))
    IFS=. read a b c d <<< "$base"
    base_num=$((a<<24|b<<16|c<<8|d))

    for ((i=0;i<COUNT;i++)); do
        ip_num=$((base_num + RANDOM % total))
        ip=$(printf "%d.%d.%d.%d" \
            $((ip_num>>24&255)) \
            $((ip_num>>16&255)) \
            $((ip_num>>8&255)) \
            $((ip_num&255)))
        test_ip "$ip"
    done
done

echo
echo "🏆 BEST IP:"
awk '{score=$2/$1; print score,$0}' ultra_result.txt | sort -nr | head -1

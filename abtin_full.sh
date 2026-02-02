#!/data/data/com.termux/files/usr/bin/bash

clear
echo "========================================="
echo "      ABTIN CDN IP SCANNER"
echo "========================================="
echo
sleep 1

# ---------- Requirements ----------
for cmd in curl awk bc; do
    command -v $cmd >/dev/null 2>&1 || {
        echo "❌ $cmd not installed | pkg install $cmd"
        exit 1
    }
done

# ---------- CDN Hosts ----------
declare -A CDNS
CDNS[Cloudflare]="speed.cloudflare.com"
CDNS[Fastly]="global.fastly.net"

# ---------- Cloudflare CIDRs (VALID & SORTED) ----------
CF_CIDRS=(
"103.21.244.0/22"
"103.22.200.0/22"
"103.31.4.0/22"
"104.16.0.0/13"
"104.24.0.0/14"
"108.162.192.0/18"
"131.0.72.0/22"
"141.101.64.0/18"
"162.158.0.0/15"
"172.64.0.0/13"
"173.245.48.0/20"
"188.114.96.0/20"
"190.93.240.0/20"
"197.234.240.0/22"
"198.41.128.0/17"
)

# ---------- Fastly CIDRs ----------
FASTLY_CIDRS=(
"23.235.32.0/20"
"43.249.72.0/22"
"103.244.50.0/24"
"103.245.222.0/23"
"146.75.0.0/16"
"151.101.0.0/16"
"199.27.72.0/21"
)

# ---------- CDN Select ----------
echo "1) Cloudflare"
echo "2) Fastly"
read -p "Select CDN: " CDN_CHOICE

[[ "$CDN_CHOICE" == "1" ]] && CDN="Cloudflare"
[[ "$CDN_CHOICE" == "2" ]] && CDN="Fastly"
[[ -z "$CDN" ]] && exit 1

HOST=${CDNS[$CDN]}

# ---------- CIDR Source ----------
echo
echo "1) Built-in ranges"
echo "2) Manual CIDR"
read -p "CIDR source: " RANGE_CHOICE

CIDRS=()
if [[ "$RANGE_CHOICE" == "2" ]]; then
    echo "Enter CIDRs (empty line to finish):"
    while read cidr; do
        [[ -z "$cidr" ]] && break
        CIDRS+=("$cidr")
    done
else
    [[ "$CDN" == "Cloudflare" ]] && CIDRS=("${CF_CIDRS[@]}") || CIDRS=("${FASTLY_CIDRS[@]}")
fi

# ---------- IP Count per Range ----------
echo
read -p "How many IPs to test per range? (example: 5): " IP_COUNT
[[ "$IP_COUNT" =~ ^[0-9]+$ ]] || { echo "Invalid number"; exit 1; }

# ---------- Test Mode ----------
echo
echo "1) Smart (low data)"
echo "2) Full"
read -p "Test mode: " MODE

if [[ "$MODE" == "2" ]]; then
    read -p "Download size KB (e.g. 500): " FILE_KB
else
    FILE_KB=100
fi

# ---------- Protocol ----------
echo
echo "1) HTTP"
echo "2) HTTPS"
echo "3) BOTH"
read -p "Protocol: " P

[[ "$P" == "1" ]] && PROTOS=("http")
[[ "$P" == "2" ]] && PROTOS=("https")
[[ "$P" == "3" ]] && PROTOS=("http" "https")

# ---------- Ports ----------
read -p "Ports (e.g. 80 443 8443): " PORT_INPUT
read -a PORTS <<< "$PORT_INPUT"

# ---------- Parallel ----------
read -p "Enable parallel? (y/n): " PAR
[[ "$PAR" == "y" ]] && MAX_JOBS=5 || MAX_JOBS=1

> result.txt

# ---------- Test Function ----------
run_test() {
    local ip=$1 proto=$2 port=$3
    local path="/__down?bytes=$((FILE_KB*1024))"

    out=$(curl -o /dev/null -s \
        --connect-timeout 4 --max-time 15 \
        --resolve "$HOST:$port:$ip" \
        -w "%{time_connect} %{speed_download}" \
        "$proto://$HOST:$port$path")

    t=$(awk '{print $1}' <<< "$out")
    s=$(awk '{print $2}' <<< "$out")
    [[ "$t" == "0" || "$s" == "0" ]] && return

    ms=$(awk "BEGIN{printf \"%.1f\",$t*1000}")
    mbps=$(awk "BEGIN{printf \"%.2f\",$s*8/1024/1024}")

    echo "$ms $mbps $proto $ip:$port $CDN" >> result.txt
    echo "OK $ip:$port → $ms ms | $mbps Mbps"
}

# ---------- Initial Scan ----------
for cidr in "${CIDRS[@]}"; do
    prefix=${cidr#*/}
    base=${cidr%/*}
    total=$((1 << (32-prefix)))
    IFS=. read a b c d <<< "$base"
    base_num=$((a<<24|b<<16|c<<8|d))

    echo
    echo "Testing $CDN $cidr"

    for ((i=0;i<IP_COUNT;i++)); do
        ip_num=$((base_num + RANDOM % total))
        ip=$(printf "%d.%d.%d.%d" \
            $((ip_num>>24&255)) \
            $((ip_num>>16&255)) \
            $((ip_num>>8&255)) \
            $((ip_num&255)))

        for proto in "${PROTOS[@]}"; do
            for port in "${PORTS[@]}"; do
                while [[ $(jobs -r | wc -l) -ge $MAX_JOBS ]]; do sleep 0.2; done
                run_test "$ip" "$proto" "$port" &
            done
        done
    done
done

wait

# ---------- Auto Re-Test ----------
awk '$1>0 {score=$2/$1; print score,$0}' result.txt \
| sort -nr | head -5 > retest_list.txt

> retest_result.txt
echo
echo "🔁 Auto Re-Test Top IPs..."

while read score ms mbps proto ipport cdn; do
    ip=${ipport%:*}
    port=${ipport#*:}
    run_test "$ip" "$proto" "$port"
done < retest_list.txt

# ---------- Final Result ----------
echo
echo "🏆 FINAL BEST IP:"
awk '$1>0 {score=$2/$1; printf "%.4f | %s ms | %s Mbps | %s | %s\n",score,$1,$2,$3,$4}' \
retest_result.txt | sort -nr | head -1 | tee final_best_ip.txt

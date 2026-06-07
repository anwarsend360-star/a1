#!/bin/bash

# Configure WAN parameters only on the inter-router link.
# Parameters are applied non-cumulatively.

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

print_step() { echo -e "${BLUE}==> ${NC}$1"; }
print_success() { echo -e "${GREEN}✅ ${NC}$1"; }
print_error() { echo -e "${RED}❌ ${NC}$1"; }

get_container_names() {
    ROUTER1=$(docker ps --format '{{.Names}}' | grep 'wan-router1' | head -1)
    ROUTER2=$(docker ps --format '{{.Names}}' | grep 'wan-router2' | head -1)
    if [ -z "$ROUTER1" ] || [ -z "$ROUTER2" ]; then
        print_error "Router containers not found"
        exit 1
    fi
}

clean_tc_rules() {
    local router=$1
    local interface=$2
    docker exec $router tc qdisc del dev $interface root 2>/dev/null || true
    docker exec $router tc qdisc del dev $interface ingress 2>/dev/null || true
}

set_bandwidth() {
    local router=$1
    local interface=$2
    local bw_mbps=$3
    docker exec $router tc qdisc add dev $interface root handle 1: tbf \
        rate ${bw_mbps}mbit burst ${bw_mbps}k limit ${bw_mbps}k mtu 1500 2>/dev/null
}

set_latency_and_loss() {
    local router=$1
    local interface=$2
    local latency_ms=$3
    local loss_percent=$4
    if [ $latency_ms -eq 0 ] && [ $loss_percent -eq 0 ]; then
        return 0
    fi
    local cmd="tc qdisc add dev $interface root netem"
    [ $latency_ms -gt 0 ] && cmd="$cmd delay ${latency_ms}ms"
    [ $loss_percent -gt 0 ] && cmd="$cmd loss ${loss_percent}%"
    docker exec $router $cmd 2>/dev/null
}

configure_wan_scenario() {
    local bw=$1
    local lat=$2
    local loss=$3

    echo
    echo "=========================================="
    echo "Configuring WAN Scenario:"
    echo "   Bandwidth: ${bw} Mbps (WAN link)"
    echo "   One-way latency: ${lat} ms (WAN link)"
    echo "   Packet loss: ${loss}% (WAN link)"
    echo "=========================================="

    get_container_names

    WAN_IFACE_R1="eth2"
    WAN_IFACE_R2="eth1"

    clean_tc_rules $ROUTER1 $WAN_IFACE_R1
    clean_tc_rules $ROUTER2 $WAN_IFACE_R2

    if [ $bw -gt 0 ]; then
        set_bandwidth $ROUTER1 $WAN_IFACE_R1 $bw
        print_success "Bandwidth ${bw}Mbps set on $ROUTER1:$WAN_IFACE_R1"
    fi

    set_latency_and_loss $ROUTER1 $WAN_IFACE_R1 $lat $loss
    print_success "Latency ${lat}ms and loss ${loss}% set on $ROUTER1:$WAN_IFACE_R1"
}

verify_connectivity() {
    local source=$(docker ps --format '{{.Names}}' | grep 'source' | head -1)
    local dest_ip="10.0.4.10"

    echo
    print_step "Running connectivity test (100 pings)..."
    local ping_result
    ping_result=$(docker exec "$source" ping -c 100 "$dest_ip" 2>/dev/null || true)

    local loss
    loss=$(printf '%s' "$ping_result" | awk -F', ' '/packet loss/ { gsub(/%/, "", $3); print $3 }')
    local avg_rtt
    avg_rtt=$(printf '%s' "$ping_result" | awk -F'/' '/rtt/ {print $5}')

    if [ -z "$loss" ]; then
        loss="N/A"
    fi
    if [ -z "$avg_rtt" ]; then
        avg_rtt="N/A"
    fi

    echo "   Measured packet loss: ${loss}%"
    echo "   Measured avg RTT: ${avg_rtt} ms"
    if [ "$avg_rtt" != "N/A" ]; then
        local one_way_delay
        one_way_delay=$(awk -v rtt="$avg_rtt" 'BEGIN { printf "%.1f", rtt/2 }')
        echo "   Approx one-way delay: ${one_way_delay} ms"
    else
        echo "   Approx one-way delay: N/A"
    fi
}

main() {
    if [ $# -ne 3 ]; then
        echo "Usage: $0 <bandwidth_mbps> <latency_ms> <loss_percent>"
        echo "Example: $0 10 50 2"
        exit 1
    fi

    configure_wan_scenario $1 $2 $3
    verify_connectivity
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi

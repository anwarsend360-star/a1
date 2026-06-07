#!/bin/bash

# Run all 72 experiments automatically.
set -e

RED='\033[0;31m'; GREEN='\033[0;32m'; BLUE='\033[0;34m'; NC='\033[0m'
print_step() { echo -e "${BLUE}========================================${NC}\n${BLUE}📌 $1${NC}\n${BLUE}========================================${NC}"; }
print_success() { echo -e "${GREEN}✅ $1${NC}"; }

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"
mkdir -p data/{textual,binary} scripts results/{raw,processed,figures} frr-router1 frr-router2 topologies
chmod +x scripts/*.sh scripts/*.py 2>/dev/null || true
SUDO=''
if [ "$(id -u)" -ne 0 ]; then
    if command -v sudo >/dev/null 2>&1; then
        SUDO='sudo'
    else
        echo 'This script requires root privileges to create host veth pairs.'
        exit 1
    fi
fi

install_tools() {
    local node=$1
    print_step "Installing prerequisites on $node"
    docker exec $node bash /scripts/setup_container.sh
}

cleanup_docker_topology() {
    docker rm -f source destination wan-router1 wan-router2 2>/dev/null || true
    ${SUDO} ip link del veth-src 2>/dev/null || true
    ${SUDO} ip link del veth-src-r1 2>/dev/null || true
    ${SUDO} ip link del veth-r1-r2 2>/dev/null || true
    ${SUDO} ip link del veth-r2-r1 2>/dev/null || true
    ${SUDO} ip link del veth-r2-dst 2>/dev/null || true
    ${SUDO} ip link del veth-dst-r2 2>/dev/null || true
}

container_pid() {
    docker inspect -f '{{.State.Pid}}' "$1"
}

create_veth_pair() {
    local left_container=$1
    local left_if=$2
    local right_container=$3
    local right_if=$4
    local left_veth=$5
    local right_veth=$6

    local left_pid
    local right_pid

    left_pid=$(container_pid "$left_container")
    right_pid=$(container_pid "$right_container")

    ${SUDO} ip link add "$left_veth" type veth peer name "$right_veth"
    ${SUDO} ip link set "$left_veth" netns "$left_pid"
    ${SUDO} ip link set "$right_veth" netns "$right_pid"

    docker exec "$left_container" ip link set dev "$left_veth" name "$left_if"
    docker exec "$left_container" ip link set "$left_if" up

    docker exec "$right_container" ip link set dev "$right_veth" name "$right_if"
    docker exec "$right_container" ip link set "$right_if" up
}

deploy_docker_topology() {
    print_step "Deploying Docker topology"
    cleanup_docker_topology

    docker run -d --network bridge --dns 1.1.1.1 --cap-add=NET_ADMIN \
        --sysctl net.ipv4.conf.all.rp_filter=0 \
        --sysctl net.ipv4.conf.default.rp_filter=0 \
        --sysctl net.ipv4.ip_forward=0 \
        --name source \
        -v "$PROJECT_DIR/scripts":/scripts \
        -v "$PROJECT_DIR/data":/data \
        -v "$PROJECT_DIR/results":/results \
        -v /var/run/docker.sock:/var/run/docker.sock \
        ubuntu:24.04 sleep infinity

    docker run -d --network bridge --dns 1.1.1.1 --cap-add=NET_ADMIN \
        --sysctl net.ipv4.conf.all.rp_filter=0 \
        --sysctl net.ipv4.conf.default.rp_filter=0 \
        --sysctl net.ipv4.ip_forward=0 \
        --name destination \
        -v "$PROJECT_DIR/scripts":/scripts \
        -v "$PROJECT_DIR/data":/data \
        -v "$PROJECT_DIR/results":/results \
        ubuntu:24.04 sleep infinity

    docker run -d --network bridge --dns 1.1.1.1 --cap-add=NET_ADMIN \
        --sysctl net.ipv4.conf.all.rp_filter=0 \
        --sysctl net.ipv4.conf.default.rp_filter=0 \
        --sysctl net.ipv4.ip_forward=1 \
        --name wan-router1 \
        -v "$PROJECT_DIR/scripts":/scripts \
        -v "$PROJECT_DIR/data":/data \
        -v "$PROJECT_DIR/results":/results \
        ubuntu:24.04 sleep infinity

    docker run -d --network bridge --dns 1.1.1.1 --cap-add=NET_ADMIN \
        --sysctl net.ipv4.conf.all.rp_filter=0 \
        --sysctl net.ipv4.conf.default.rp_filter=0 \
        --sysctl net.ipv4.ip_forward=1 \
        --name wan-router2 \
        -v "$PROJECT_DIR/scripts":/scripts \
        -v "$PROJECT_DIR/data":/data \
        -v "$PROJECT_DIR/results":/results \
        ubuntu:24.04 sleep infinity

    sleep 3

    install_tools source
    install_tools destination
    install_tools wan-router1
    install_tools wan-router2

    print_step "Connecting manual veth topology"
    create_veth_pair source eth1 wan-router1 eth1 veth-src veth-src-r1
    create_veth_pair wan-router1 eth2 wan-router2 eth1 veth-r1-r2 veth-r2-r1
    create_veth_pair wan-router2 eth2 destination eth1 veth-r2-dst veth-dst-r2

    print_step "Configuring manual topology IP addresses"
    docker exec source ip addr add 10.0.1.10/24 dev eth1 || true
    docker exec source ip link set eth1 up
    docker exec destination ip addr add 10.0.4.10/24 dev eth1 || true
    docker exec destination ip link set eth1 up
    docker exec wan-router1 ip addr add 10.0.1.2/24 dev eth1 || true
    docker exec wan-router1 ip addr add 10.0.2.2/24 dev eth2 || true
    docker exec wan-router1 ip link set eth1 up
    docker exec wan-router1 ip link set eth2 up
    docker exec wan-router2 ip addr add 10.0.2.3/24 dev eth1 || true
    docker exec wan-router2 ip addr add 10.0.4.2/24 dev eth2 || true
    docker exec wan-router2 ip link set eth1 up
    docker exec wan-router2 ip link set eth2 up

    docker exec wan-router1 sysctl -w net.ipv4.ip_forward=1
    docker exec wan-router2 sysctl -w net.ipv4.ip_forward=1

    docker exec wan-router1 ip route add 10.0.4.0/24 via 10.0.2.3 dev eth2 || true
    docker exec wan-router2 ip route add 10.0.1.0/24 via 10.0.2.2 dev eth1 || true
    docker exec source ip route add 10.0.4.0/24 via 10.0.1.2 dev eth1 || true
    docker exec destination ip route add 10.0.1.0/24 via 10.0.4.2 dev eth1 || true
}

deploy_environment() {
    if command -v containerlab >/dev/null 2>&1; then
        print_step "Deploying Containerlab environment"
        sudo containerlab destroy -t topologies/wan-topology-2routers.yml 2>/dev/null || true
        sudo containerlab deploy -t topologies/wan-topology-2routers.yml
        sleep 10
    else
        deploy_docker_topology
    fi
}

deploy_environment

SOURCE=$(docker ps --format '{{.Names}}' | grep 'source' | head -1)
DEST=$(docker ps --format '{{.Names}}' | grep 'destination' | head -1)
ROUTER1=$(docker ps --format '{{.Names}}' | grep 'wan-router1' | head -1)
ROUTER2=$(docker ps --format '{{.Names}}' | grep 'wan-router2' | head -1)

if [ "${DEPLOY_ONLY:-0}" -eq 1 ]; then
    print_success "Environment deployed. Source=$SOURCE, Destination=$DEST, Router1=$ROUTER1, Router2=$ROUTER2"
    exit 0
fi

install_tools $SOURCE
install_tools $DEST
install_tools $ROUTER1
install_tools $ROUTER2

enable_forwarding() {
    local node=$1
    print_step "Enabling IP forwarding on $node"
    docker exec $node iptables -P FORWARD ACCEPT
    docker exec $node iptables -A FORWARD -i eth1 -o eth2 -j ACCEPT || true
    docker exec $node iptables -A FORWARD -i eth2 -o eth1 -j ACCEPT || true
}

enable_forwarding $ROUTER1
enable_forwarding $ROUTER2

if [ ! -f data/textual/sample.txt ] || [ ! -f data/binary/sample.bin ]; then
    print_step "Generating test data"
    docker exec $SOURCE python3 /scripts/generate_test_data.py
fi

LATENCIES=(10 50 100)
LOSSES=(0 2)
ALGOS=("lz4" "gzip" "zstd")
DATA_TYPES=("textual" "binary")
REPS=2
BANDWIDTH=10

RESULTS_CSV="$PROJECT_DIR/results/raw/all_results.csv"
echo "latency_ms,loss_percent,algorithm,data_type,repetition,compression_time_s,compression_ratio,transfer_time_s,effective_throughput_mbps,decompression_time_s,integrity_ok" > $RESULTS_CSV

TOTAL=$(( ${#LATENCIES[@]} * ${#LOSSES[@]} * ${#ALGOS[@]} * ${#DATA_TYPES[@]} * REPS ))
print_step "Starting $TOTAL experiments"

EXP_ID=0
for lat in "${LATENCIES[@]}"; do
    for loss in "${LOSSES[@]}"; do
        print_step "Configuring WAN: ${BANDWIDTH}Mbps, ${lat}ms, ${loss}% loss"
        ./scripts/wan_configurer_2routers.sh $BANDWIDTH $lat $loss
        sleep 2
        for algo in "${ALGOS[@]}"; do
            for dtype in "${DATA_TYPES[@]}"; do
                for rep in $(seq 1 $REPS); do
                    EXP_ID=$((EXP_ID+1))
                    echo "Running $EXP_ID/$TOTAL: $algo $dtype L${lat} Loss${loss} rep${rep}"
                    docker exec $SOURCE python3 /scripts/compression_benchmark.py \
                        --algorithm $algo --data-type $dtype --bandwidth $BANDWIDTH \
                        --latency $lat --loss $loss --repetition $rep \
                        --output-csv /results/raw/temp.csv
                    docker exec $SOURCE cat /results/raw/temp.csv | tail -n +2 >> $RESULTS_CSV
                    docker exec $SOURCE rm -f /results/raw/temp.csv
                done
            done
        done
    done
 done

print_success "All experiments finished. Results in $RESULTS_CSV"
print_step "Running statistical analysis"
python3 scripts/statistical_analysis.py --input $RESULTS_CSV --output-dir results/processed

echo
echo "Environment still running. To destroy: sudo containerlab destroy -t topologies/wan-topology-2routers.yml"

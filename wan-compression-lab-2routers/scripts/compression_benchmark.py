#!/usr/bin/env python3

"""
Single experiment: compress, transfer, measure metrics, verify integrity.
"""

import subprocess
import time
import os
import hashlib
import argparse
import csv


def run_cmd(cmd):
    result = subprocess.run(cmd, shell=True, capture_output=True, text=True)
    return result.stdout, result.stderr, result.returncode


def sha256_file(filepath):
    sha = hashlib.sha256()
    with open(filepath, 'rb') as f:
        for block in iter(lambda: f.read(4096), b''):
            sha.update(block)
    return sha.hexdigest()


def compress(algorithm, input_file, output_file):
    if os.path.exists(output_file):
        os.remove(output_file)

    cmd_map = {
        'lz4': f'lz4 -0 -f {input_file} {output_file}',
        'gzip': f'gzip -6 -c {input_file} > {output_file}',
        'zstd': f'zstd -3 -c {input_file} > {output_file}'
    }
    start = time.perf_counter()
    _, stderr, rc = run_cmd(cmd_map[algorithm])
    end = time.perf_counter()
    if rc != 0:
        raise RuntimeError(f"Compression failed: {stderr}")
    return end - start


def transfer_and_receive(source_file, dest_container, dest_ip, dest_path, port=9999):
    listener = subprocess.Popen(
        f"docker exec {dest_container} sh -lc 'nc -l -p {port} > {dest_path}'",
        shell=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    time.sleep(1)

    start = time.time()
    run_cmd(f"cat {source_file} | nc -w 20 {dest_ip} {port}")
    end = time.time()

    listener.terminate()
    listener.wait(timeout=10)

    return end - start


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--algorithm', required=True, choices=['lz4','gzip','zstd'])
    parser.add_argument('--data-type', required=True, choices=['textual','binary'])
    parser.add_argument('--bandwidth', type=int, default=10)
    parser.add_argument('--latency', type=int, required=True)
    parser.add_argument('--loss', type=int, required=True)
    parser.add_argument('--repetition', type=int, required=True)
    parser.add_argument('--output-csv', required=True)
    args = parser.parse_args()

    data_dir = '/data'
    input_file = f"{data_dir}/{args.data_type}/sample.txt" if args.data_type == 'textual' else f"{data_dir}/{args.data_type}/sample.bin"
    compressed_file = f"/tmp/compressed.{args.algorithm}"

    dest_container = subprocess.check_output(
        "docker ps --format '{{.Names}}' | grep destination | head -1",
        shell=True,
        text=True
    ).strip()
    dest_ip = "10.0.4.10"
    dest_compressed = f"/tmp/recv_{args.algorithm}.compressed"

    comp_time = compress(args.algorithm, input_file, compressed_file)

    orig_size = os.path.getsize(input_file)
    comp_size = os.path.getsize(compressed_file)
    ratio = orig_size / comp_size if comp_size else 0

    transfer_time = transfer_and_receive(compressed_file, dest_container, dest_ip, dest_compressed, 9999)

    decompress_cmd = {
        'lz4': f"lz4 -d -f {dest_compressed} /tmp/decompressed",
        'gzip': f"gunzip -c {dest_compressed} > /tmp/decompressed",
        'zstd': f"zstd -d -c {dest_compressed} > /tmp/decompressed"
    }[args.algorithm]

    start = time.time()
    subprocess.run(f"docker exec {dest_container} {decompress_cmd}", shell=True, check=True)
    decomp_time = time.time() - start

    orig_sha = sha256_file(input_file)
    dest_sha = subprocess.check_output(
        f"docker exec {dest_container} sha256sum /tmp/decompressed | cut -d' ' -f1",
        shell=True,
        text=True
    ).strip()
    integrity_ok = (orig_sha == dest_sha)

    effective_mbps = (orig_size * 8) / (transfer_time * 1e6) if transfer_time > 0 else 0

    result = {
        'latency_ms': args.latency,
        'loss_percent': args.loss,
        'algorithm': args.algorithm,
        'data_type': args.data_type,
        'repetition': args.repetition,
        'compression_time_s': round(comp_time, 4),
        'compression_ratio': round(ratio, 2),
        'transfer_time_s': round(transfer_time, 4),
        'effective_throughput_mbps': round(effective_mbps, 2),
        'decompression_time_s': round(decomp_time, 4),
        'integrity_ok': integrity_ok
    }

    file_exists = os.path.isfile(args.output_csv)
    with open(args.output_csv, 'a', newline='') as f:
        writer = csv.DictWriter(f, fieldnames=result.keys())
        if not file_exists:
            writer.writeheader()
        writer.writerow(result)

    print(f"Done: {args.algorithm} {args.data_type} L{args.latency} Loss{args.loss} rep{args.repetition}")


if __name__ == '__main__':
    main()

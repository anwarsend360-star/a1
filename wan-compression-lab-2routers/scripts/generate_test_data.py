#!/usr/bin/env python3

"""
Generate 10 MB textual and binary datasets for compression experiments.
"""

import os
import random


def generate_textual_data(filepath, size_mb=10):
    size_bytes = size_mb * 1024 * 1024
    patterns = [
        "2024-01-15 10:30:45 INFO Server started on port 8080\n",
        "<html><head><title>Page</title></head><body>Content here</body></html>\n",
        "user=johndoe action=login status=success ip=192.168.1.1\n",
        "GET /api/data HTTP/1.1 200 OK\n",
        "ERROR: connection timeout retry=3\n",
        "config param=value setting=enabled\n",
    ]

    with open(filepath, 'w', encoding='utf-8') as f:
        written = 0
        while written < size_bytes:
            chunk = random.choice(patterns) * 10
            f.write(chunk)
            written += len(chunk.encode('utf-8'))

    print(f"Generated textual data: {filepath} ({size_mb} MB)")


def generate_binary_data(filepath, size_mb=10):
    size_bytes = size_mb * 1024 * 1024
    with open(filepath, 'wb') as f:
        remaining = size_bytes
        while remaining > 0:
            chunk = os.urandom(min(remaining, 4096))
            f.write(chunk)
            remaining -= len(chunk)
    print(f"Generated binary data: {filepath} ({size_mb} MB)")


def main():
    base = os.path.dirname(os.path.abspath(__file__))
    data_dir = os.path.join(base, '..', 'data')
    os.makedirs(os.path.join(data_dir, 'textual'), exist_ok=True)
    os.makedirs(os.path.join(data_dir, 'binary'), exist_ok=True)

    generate_textual_data(os.path.join(data_dir, 'textual', 'sample.txt'), 10)
    generate_binary_data(os.path.join(data_dir, 'binary', 'sample.bin'), 10)


if __name__ == '__main__':
    main()

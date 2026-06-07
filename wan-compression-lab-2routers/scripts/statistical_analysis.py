#!/usr/bin/env python3

"""
Descriptive statistics, two-way ANOVA, Tukey HSD.
"""

import os
import pandas as pd
import argparse
from statsmodels.formula.api import ols
from statsmodels.stats.multicomp import pairwise_tukeyhsd


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--input', required=True)
    parser.add_argument('--output-dir', default='./results/processed')
    args = parser.parse_args()

    df = pd.read_csv(args.input)
    print("=== Descriptive Statistics ===")
    print(df.groupby(['algorithm','data_type','latency_ms','loss_percent'])['effective_throughput_mbps'].describe())

    for algo in df['algorithm'].unique():
        for dtype in df['data_type'].unique():
            subset = df[(df['algorithm']==algo) & (df['data_type']==dtype)]
            if len(subset) < 2:
                continue
            model = ols('effective_throughput_mbps ~ C(latency_ms) * C(loss_percent)', data=subset).fit()
            print(f"\n=== ANOVA for {algo}, {dtype} ===")
            print(model.summary())
            tukey = pairwise_tukeyhsd(subset['effective_throughput_mbps'], subset['latency_ms'], alpha=0.05)
            print(f"\nTukey HSD for latency ({algo}, {dtype}):\n{tukey}")

    pivot = df.pivot_table(
        values='effective_throughput_mbps',
        index=['latency_ms','loss_percent'],
        columns=['algorithm','data_type'],
        aggfunc='mean'
    )
    print("\n=== Mean Effective Throughput (Mbps) ===")
    print(pivot)

    summary = df.groupby(['latency_ms','loss_percent','algorithm','data_type']).agg({
        'effective_throughput_mbps': ['mean','std'],
        'compression_time_s': 'mean',
        'compression_ratio': 'mean'
    }).round(2)

    os.makedirs(args.output_dir, exist_ok=True)
    summary.to_csv(f"{args.output_dir}/summary_stats.csv")
    print(f"Summary saved to {args.output_dir}/summary_stats.csv")


if __name__ == '__main__':
    main()

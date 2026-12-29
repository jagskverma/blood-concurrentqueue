# Native comparison

[Method and caveats](../../AUDIT.md) · [Main summary](summary.csv) · [Raw trials](raw.csv) · [Sampling summary](sampling-summary.csv) · [Sampling trials](sampling.csv)

Median millions of messages per second, or millions of failed calls for empty queues. Range covers all measured trials. Ratios divide median rates. Wins count faster trials in the same round. Each reference uses the same sampling setting. The last column gives the median of trial p99 values.

## Long runs with 1,048,576 words per producer

| Workload | P/C | Batch | Method | M/s | Range | vs native | Wins | p99 µs |
|---|---|---:|---|---:|---:|---:|---:|---:|
| preallocated | 4/4 | 1 | native | 43.25 | 31.52–90.23 | reference | — | 47020.58 |
| preallocated | 4/4 | 1 | blood | 252.60 | 182.00–305.52 | 5.84× | 12/12 | 6652.54 |
| preallocated | 4/4 | 1 | adapter | 37.32 | 27.48–49.17 | 0.86× | 3/12 | 62528.21 |
| preallocated | 4/4 | 1 | isolated | 46.62 | 33.92–66.44 | 1.08× | 6/12 | 37827.02 |
| preallocated | 4/4 | 1 | packed | 38.57 | 33.97–65.26 | 0.89× | 3/12 | 80417.35 |
| preallocated | 4/4 | 1 | longer | 53.34 | 29.08–85.66 | 1.23× | 8/12 | 36254.54 |
| preallocated | 4/4 | 1 | native-no-clock | 70.71 | 44.17–87.41 | reference | — | — |
| preallocated | 4/4 | 1 | blood-no-clock | 255.65 | 211.40–304.02 | 3.62× | 12/12 | — |
| preallocated | 4/4 | 32 | native | 403.29 | 283.85–526.76 | reference | — | 2079.42 |
| preallocated | 4/4 | 32 | blood | 1873.77 | 1281.91–2136.32 | 4.65× | 12/12 | 1231.94 |
| preallocated | 4/4 | 32 | adapter | 339.09 | 235.42–439.98 | 0.84× | 2/12 | 1753.02 |
| preallocated | 4/4 | 32 | isolated | 393.36 | 251.66–474.36 | 0.98× | 5/12 | 596.83 |
| preallocated | 4/4 | 32 | packed | 407.09 | 349.02–557.75 | 1.01× | 8/12 | 3410.65 |
| preallocated | 4/4 | 32 | longer | 421.70 | 201.14–608.06 | 1.05× | 8/12 | 1277.90 |
| preallocated | 4/4 | 32 | native-no-clock | 472.57 | 278.43–579.85 | reference | — | — |
| preallocated | 4/4 | 32 | blood-no-clock | 2286.05 | 1264.12–2732.45 | 4.84× | 12/12 | — |
| preallocated | 4/1 | 1 | native | 100.63 | 73.64–135.53 | reference | — | 34170.04 |
| preallocated | 4/1 | 1 | blood | 107.12 | 92.13–152.86 | 1.06× | 5/6 | 31230.06 |
| preallocated | 4/1 | 1 | adapter | 83.03 | 47.25–90.06 | 0.83× | 0/6 | 38823.83 |
| preallocated | 4/1 | 32 | native | 292.12 | 191.12–341.36 | reference | — | 11359.23 |
| preallocated | 4/1 | 32 | blood | 837.69 | 465.26–987.72 | 2.87× | 6/6 | 3934.25 |
| preallocated | 4/1 | 32 | adapter | 244.41 | 201.44–307.12 | 0.84× | 1/6 | 11790.67 |
| preallocated | 1/4 | 1 | native | 7.71 | 6.25–9.69 | reference | — | 47580.25 |
| preallocated | 1/4 | 1 | blood | 37.39 | 36.44–39.43 | 4.85× | 6/6 | 17517.81 |
| preallocated | 1/4 | 1 | adapter | 5.45 | 4.91–5.99 | 0.71× | 0/6 | 21636.13 |
| preallocated | 1/4 | 32 | native | 58.24 | 51.32–64.70 | reference | — | 1.48 |
| preallocated | 1/4 | 32 | blood | 366.67 | 351.66–438.59 | 6.30× | 6/6 | 2039.17 |
| preallocated | 1/4 | 32 | adapter | 62.14 | 56.37–67.32 | 1.07× | 5/6 | 1.79 |
| preallocated | 1/1 | 1 | native | 29.28 | 23.15–32.89 | reference | — | 23573.67 |
| preallocated | 1/1 | 1 | blood | 94.54 | 58.73–131.69 | 3.23× | 6/6 | 2578.65 |
| preallocated | 1/1 | 1 | adapter | 10.95 | 7.66–13.81 | 0.37× | 0/6 | 24898.67 |
| preallocated | 1/1 | 32 | native | 148.30 | 82.95–206.00 | reference | — | 569.54 |
| preallocated | 1/1 | 32 | blood | 806.83 | 489.34–1065.04 | 5.44× | 6/6 | 283.60 |
| preallocated | 1/1 | 32 | adapter | 161.93 | 80.37–193.33 | 1.09× | 2/6 | 49.29 |

## Short runs with a full quota of 131,072 words

| Workload | P/C | Batch | Method | M/s | Range | vs native | Wins | p99 µs |
|---|---|---:|---|---:|---:|---:|---:|---:|
| preallocated | 1/1 | 1 | native | 38.43 | 36.55–42.21 | reference | — | 2388.38 |
| preallocated | 1/1 | 1 | blood | 128.73 | 119.67–140.65 | 3.35× | 6/6 | 287.98 |
| preallocated | 1/1 | 32 | native | 177.44 | 175.64–186.89 | reference | — | 6.81 |
| preallocated | 1/1 | 32 | blood | 1112.75 | 1071.44–1134.01 | 6.27× | 6/6 | 35.29 |
| preallocated | 1/4 | 1 | native | 8.18 | 6.42–8.95 | reference | — | 3713.33 |
| preallocated | 1/4 | 1 | blood | 41.72 | 37.94–56.96 | 5.10× | 6/6 | 2060.52 |
| preallocated | 1/4 | 32 | native | 48.19 | 39.47–57.99 | reference | — | 1.79 |
| preallocated | 1/4 | 32 | blood | 355.61 | 269.42–432.22 | 7.38× | 6/6 | 188.88 |
| preallocated | 4/1 | 1 | native | 88.24 | 67.57–140.68 | reference | — | 4772.29 |
| preallocated | 4/1 | 1 | blood | 99.47 | 68.42–155.05 | 1.13× | 5/6 | 4047.35 |
| preallocated | 4/1 | 32 | native | 395.20 | 313.37–502.25 | reference | — | 1041.19 |
| preallocated | 4/1 | 32 | blood | 911.19 | 723.70–1065.90 | 2.31× | 6/6 | 461.98 |
| preallocated | 4/4 | 1 | native | 49.63 | 32.39–78.63 | reference | — | 6333.56 |
| preallocated | 4/4 | 1 | blood | 238.33 | 100.53–271.92 | 4.80× | 6/6 | 573.23 |
| preallocated | 4/4 | 32 | native | 485.33 | 426.99–581.47 | reference | — | 334.73 |
| preallocated | 4/4 | 32 | blood | 1805.66 | 797.65–1975.03 | 3.72× | 6/6 | 155.88 |
| growth | 1/1 | 1 | native | 79.94 | 79.65–80.10 | reference | — | 1197.21 |
| growth | 1/1 | 1 | blood | 74.57 | 69.69–76.21 | 0.93× | 0/6 | 989.46 |
| growth | 1/1 | 32 | native | 377.72 | 331.34–384.94 | reference | — | 198.31 |
| growth | 1/1 | 32 | blood | 476.54 | 423.84–494.92 | 1.26× | 6/6 | 154.46 |
| growth | 1/4 | 1 | native | 8.92 | 8.64–10.22 | reference | — | 13990.54 |
| growth | 1/4 | 1 | blood | 29.69 | 9.19–30.38 | 3.33× | 6/6 | 3427.33 |
| growth | 1/4 | 32 | native | 199.08 | 196.20–205.71 | reference | — | 423.44 |
| growth | 1/4 | 32 | blood | 185.85 | 154.61–246.90 | 0.93× | 2/6 | 400.73 |
| growth | 4/1 | 1 | native | 110.01 | 93.15–118.28 | reference | — | 3812.65 |
| growth | 4/1 | 1 | blood | 66.96 | 60.00–83.46 | 0.61× | 0/6 | 5974.56 |
| growth | 4/1 | 32 | native | 227.88 | 212.90–374.66 | reference | — | 1328.13 |
| growth | 4/1 | 32 | blood | 430.17 | 406.42–486.56 | 1.89× | 6/6 | 780.96 |
| growth | 4/4 | 1 | native | 156.67 | 136.21–170.76 | reference | — | 1982.00 |
| growth | 4/4 | 1 | blood | 117.94 | 80.63–154.44 | 0.75× | 1/6 | 2591.87 |
| growth | 4/4 | 32 | native | 298.16 | 257.51–545.38 | reference | — | 1270.92 |
| growth | 4/4 | 32 | blood | 579.56 | 179.52–677.45 | 1.94× | 5/6 | 523.96 |
| skew | 4/1 | 1 | native | 41.12 | 29.51–61.02 | reference | — | 2805.04 |
| skew | 4/1 | 1 | blood | 87.23 | 60.78–122.58 | 2.12× | 6/6 | 589.60 |
| skew | 4/1 | 32 | native | 243.06 | 226.47–490.81 | reference | — | 258.52 |
| skew | 4/1 | 32 | blood | 1008.40 | 344.74–1087.18 | 4.15× | 6/6 | 45.10 |
| skew | 4/4 | 1 | native | 10.67 | 10.00–10.96 | reference | — | 4693.71 |
| skew | 4/4 | 1 | blood | 47.13 | 40.30–51.70 | 4.42× | 6/6 | 1754.17 |
| skew | 4/4 | 32 | native | 56.34 | 52.16–59.59 | reference | — | 26.60 |
| skew | 4/4 | 32 | blood | 368.65 | 343.69–418.27 | 6.54× | 6/6 | 251.71 |
| empty | 1/1 | 1 | native | 450.52 | 422.81–496.64 | reference | — | — |
| empty | 1/1 | 1 | blood | 251.69 | 221.94–265.26 | 0.56× | 0/6 | — |
| empty | 1/1 | 32 | native | 351.05 | 350.58–390.10 | reference | — | — |
| empty | 1/1 | 32 | blood | 270.00 | 268.11–270.09 | 0.77× | 0/6 | — |
| empty | 1/4 | 1 | native | 1159.13 | 938.39–1201.00 | reference | — | — |
| empty | 1/4 | 1 | blood | 625.16 | 479.55–680.97 | 0.54× | 0/6 | — |
| empty | 1/4 | 32 | native | 830.55 | 793.98–1010.03 | reference | — | — |
| empty | 1/4 | 32 | blood | 573.92 | 527.39–655.09 | 0.69× | 0/6 | — |
| empty | 4/1 | 1 | native | 181.71 | 126.62–244.40 | reference | — | — |
| empty | 4/1 | 1 | blood | 110.56 | 81.50–145.54 | 0.61× | 0/6 | — |
| empty | 4/1 | 32 | native | 83.99 | 76.71–133.78 | reference | — | — |
| empty | 4/1 | 32 | blood | 77.05 | 76.21–95.32 | 0.92× | 1/6 | — |
| empty | 4/4 | 1 | native | 406.85 | 360.08–594.29 | reference | — | — |
| empty | 4/4 | 1 | blood | 268.40 | 154.75–338.33 | 0.66× | 0/6 | — |
| empty | 4/4 | 32 | native | 466.28 | 451.31–485.10 | reference | — | — |
| empty | 4/4 | 32 | blood | 390.93 | 388.16–476.03 | 0.84× | 1/6 | — |

## Interleaved sampling check with 24 rounds per batch size

| Workload | P/C | Batch | Method | M/s | Range | vs native | Wins | p99 µs |
|---|---|---:|---|---:|---:|---:|---:|---:|
| preallocated | 4/4 | 1 | native | 49.17 | 34.25–90.55 | reference | — | 50991.71 |
| preallocated | 4/4 | 1 | blood | 258.64 | 159.20–307.41 | 5.26× | 24/24 | 5816.13 |
| preallocated | 4/4 | 1 | native-no-clock | 53.20 | 32.02–88.31 | reference | — | — |
| preallocated | 4/4 | 1 | blood-no-clock | 262.21 | 166.55–346.00 | 4.93× | 24/24 | — |
| preallocated | 4/4 | 32 | native | 461.82 | 269.00–575.45 | reference | — | 2102.04 |
| preallocated | 4/4 | 32 | blood | 1867.24 | 563.53–2327.58 | 4.04× | 24/24 | 1282.08 |
| preallocated | 4/4 | 32 | native-no-clock | 449.50 | 169.86–573.81 | reference | — | — |
| preallocated | 4/4 | 32 | blood-no-clock | 2230.35 | 292.51–2983.24 | 4.96× | 23/24 | — |

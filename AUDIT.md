# Native C++ benchmark audit

**Use about 5× for the preallocated four-producer, four-consumer throughput test on this M5.** The earlier [6.12× scalar and 5.99× batch comparison](BENCHMARK.md) used an adapter that disadvantaged upstream. Native C++ still trailed in this specific case. It won several growth tests and every empty-poll configuration. These figures compare two different queue designs.

## Primary result

The strongest repeat interleaved all four variants in every possible order, with 24 measured rounds per batch size. Each trial sent 4,194,304 distinct 64-bit IDs. For throughput, use the first two rows. The other rows repeat the original sampling policy to measure latency.

| Batch | Message timestamps | Blood M/s | Native C++ M/s | Ratio of medians | Median paired ratio | Paired range | Blood wins |
|---:|---|---:|---:|---:|---:|---:|---:|
| 1 | Off | 262.21 | 53.20 | **4.93×** | 4.98× | 1.93–9.64× | 24/24 |
| 32 | Off | 2,230.35 | 449.50 | **4.96×** | 4.98× | 0.54–8.30× | 23/24 |
| 1 | Every 128 words | 258.64 | 49.17 | 5.26× | 4.78× | 2.81–8.45× | 24/24 |
| 32 | Every 128 words | 1,867.24 | 461.82 | 4.04× | 3.98× | 1.10–6.98× | 24/24 |

Sampled scalar p99 was **5.82 ms for Blood and 50.99 ms for native C++**. Batch p99 was **1.28 ms and 2.10 ms**. The producer runs at full speed, so these values include queue buildup. They do not measure the execution time of a call. The slowest unsampled Blood batch run reached only 292.51 M/s. It remains in the results.

[Interleaved trials](results/native/sampling.csv) · [Interleaved summary](results/native/sampling-summary.csv) · [All configurations](results/native/measurements.md) · [Main raw data](results/native/raw.csv) · [Main summary](results/native/summary.csv)

## Did the old driver favor Blood?

Yes. The first sweep reran the original adapter beside four C++ variants and Blood. These medians use 12 measured rounds, with message timestamps enabled. Each method occupied each position twice.

| 4/4 method | Scalar M/s | Batch 32 M/s |
|---|---:|---:|
| C++ via original adapter | 37.32 | 339.09 |
| C++ via adapter with isolated tokens | 46.62 | 393.36 |
| Native C++ with packed tokens | 38.57 | 407.09 |
| Native C++ with isolated tokens, default traits | 43.25 | 403.29 |
| Native C++ with isolated tokens and longer rotation quota | 53.34 | 421.70 |
| Blood | 252.60 | 1,873.77 |

- **Token layout mattered most clearly for scalar calls.** Spacing the tokens raised the adapter median by 25% and the native median by 12%. Each isolated variant won 9 of 12 scalar pairs against its packed equivalent. This is consistent with false sharing. No hardware counter measured it directly. Native batch throughput changed by about −1% with spacing.
- **The adapter penalty varied.** With packed tokens, direct C++ improved batch throughput by 20% and won 12/12 pairs. With isolated tokens, direct C++ won 6/12 scalar and 7/12 batch pairs against the isolated adapter. A fixed correction factor would be misleading.
- **The rotation policy matters.** Raising the upstream quota from 256 to 2,048 increased the native scalar median by 23% and won 8/12 pairs. That configuration reached 53.34 M/s, leaving Blood at 4.74×. The primary result keeps upstream defaults.
- **Timing windows matter.** The first sampled native comparisons gave 5.84× and 4.65×. Separate unsampled runs gave 3.62× and 4.84×. The second sweep interleaved sampling settings to reduce this confound. Sampling alone cannot explain the gap.
- **The 4/4 case favors Blood.** In the long sampled 4/1 scalar test, Blood achieved 107.12 M/s against 100.63 M/s, just 1.06×. In short 4/4 scalar growth, C++ reached 156.67 M/s against Blood's 117.94 M/s. C++ won three of four scalar growth configurations and all eight empty-poll configurations. See the [full tables](results/native/measurements.md).

## What changed in the comparator

The original [Blood driver](comparison/lab.blood) called [ref_send and ref_poll](comparison/adapter.cpp) once per operation. Each call crossed a separately compiled C ABI boundary, looked up a token and selected scalar or bulk. In the old adapter four mutable 32-byte consumer tokens occupied 128 consecutive bytes. Neighbors can share a 128-byte cache line on this M5. Blood consumers keep their own token state. The old long run already disabled C++ memory tracking. The shorter historical run enabled it.

The [native program](comparison/native.cpp) uses direct templated calls, fixed batch widths, std::thread workers and separately aligned consumer tokens. It includes the unmodified header from cameron314/concurrentqueue at `7b1c1bb6789455e210e56a28891d3925de8cfafc`. It runs without Blood or the adapter. The Apple Clang 21 build used `-O3 -DNDEBUG -std=c++17 -pthread`. Blood 0.0.25 used `--release --opt 3`. Disassembly showed Arm atomic instructions in both binaries. No C++ run here defines MCDBGQ_TRACKMEM. The zero in its block column means unavailable.

| Variant | Worker | Consumer storage | Upstream rotation quota |
|---|---|---|---:|
| adapter | Blood calling C++ | 32-byte stride | 256 |
| isolated | Blood calling C++ | 128-byte stride | 256 |
| packed | Native C++ | 32-byte stride | 256 |
| native | Native C++ | 128-byte stride | 256 |
| longer | Native C++ | 128-byte stride | 2,048 |

The same-driver comparisons isolate token spacing. Moving from the adapter to native also changes scheduling, the barrier implementation, buffer layout, compiler visibility and clock implementation. That comparison cannot isolate the cost of an ABI call.

## Work and validation

- Producers send contiguous 64-bit IDs. A transfer counts once at the consumer. Batch 32 counts the actual return length. Every run checks the count, ID sum and sample count after joining. The empty mode counts failed calls instead. Both use explicit producer and consumer tokens, the default 32-word block size and the same polling and final drain rules.
- Each full producer sends 1,048,576 words in long runs or 131,072 in short runs. Each reserves that many slots, fills them and waits for one consumer to drain them before timing. Upstream pools the total reserve. Blood partitions it per producer. Growth starts with zero payload blocks and delays consumption until production ends. Blood still allocates its fixed directories before timing. Skew reduces all but the first producer to 1/16. Empty starts after the untimed drain.
- Both take the interval from the earliest post-barrier worker start to the latest worker finish. Setup, token construction, prefill, sorting and teardown fall outside. Sampled runs stamp every 128th ID immediately before sending and read the clock during receipt. This measures time in flight under unpaced load, including backlog and scheduling. The p99 column is the median of trial p99 values. No-clock variants retain the interval timer, payload work and checksum, and remove message timestamp collection. No latency values are available for those runs.
- Full checks before timing covered 64 seeded stress schedules, boundary and reuse checks, 96 verification cases in each of three Blood drivers and 134 native checks. Verification checks IDs and uniqueness individually. One consumer observes producer FIFO directly. With several consumers the driver checks each consumer's subsequence within each producer. The separate Blood queue tests check claim order. A checksum alone cannot exclude every corruption.
- Each trial uses a fresh process with a 25-second timeout. Trial zero warms the host and is excluded. The main sweep has 636 measurements and 90 warm-ups. The long 4/4 comparison balances six methods over 12 rounds, then separately alternates the two unsampled runs. Other long cells use six permutations of three methods. Short cells alternate native and Blood for six rounds. The second sweep uses all 24 orders of the four sampled and unsampled methods per width, with 192 measurements and eight warm-ups.
- [Main load checks](results/native/load.csv) and [sampling load checks](results/native/sampling-load.csv) record the total CPU percentage and a busy flag before each round, including retries. The script waits at 330% total or detected competing jobs. The sensitivity sweep added another observed process name to the guard. Background work can start during a round. There was no core pinning, frequency control or exclusive access. Short batches can take only a few milliseconds. Treat the ranges as observed variation.

## Why the queues can differ

[Blood](queue.blood) has a fixed number of lanes, a bounded per-lane directory, separate padded head and tail counters, a cached acquired tail and a single successful head CAS per contiguous claim. It records block completion and can yield after a contested scan. Tokens rotate locally after up to 2,048 words. The [upstream implementation](https://github.com/cameron314/concurrentqueue/blob/7b1c1bb6789455e210e56a28891d3925de8cfafc/concurrentqueue.h) supports dynamic expansion and more general token and element lifetimes. Its explicit dequeue path reserves optimistically and then advances the head. Its head, tail and reservation counters are adjacent. The default consumer policy uses a global rotation offset. Bulk calls can span producers. Matching the numeric rotation quota leaves these differences intact.

A warmed single pass with a known capacity favors a specialized queue. The test cannot assign the remaining gap to individual atomic operations, demonstrate lock freedom, or predict performance for arbitrary Blood and C++ programs. The [stock upstream workloads](results/upstream.csv) use different accounting and do not enter the ratios.

## Reproduce

Use the [README commands](README.md#verify-against-native-c) and the [build decisions](DECISIONS.md). The [sweep](comparison/audit.sh) preserves historical data. The [Blood report](audit-report/report.blood) validates the recorded trials and computes rates, latency, empty polls, peak process RSS and matched-round ratios. The raw times use ns. Summaries use µs and MiB. The ratio column divides median rates. Paired columns divide rates within each round before summarizing.

For an independent race check, the following command passed all 134 native cases with no ThreadSanitizer reports. These runs never enter the timing data.

```sh
clang++ -O1 -g -DNDEBUG -std=c++17 -pthread -fsanitize=thread comparison/native.cpp -o build/native-tsan
timeout 180 build/native-tsan check >build/check-tsan.csv
```

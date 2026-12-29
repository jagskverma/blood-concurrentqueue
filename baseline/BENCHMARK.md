> Archived before the consumer optimization. Use the [current build instructions](../README.md).

# ConcurrentQueue measurements

**For four producers and four consumers, batching helped Blood most.** In the longer preallocated runs Blood transferred 1,035 million messages/s at batch 32 against 484 million for the original C++ queue. Single-message transfers fell to 36.1 million/s against 66.0 million. C++ had lower p99 in both cases. Use the batch path when throughput matters and jobs can tolerate the observed queue delay.

[Full measurements](results/measurements.md) · [Summary CSV](results/summary.csv) · [Main trials](results/raw.csv) · [Longer trials](results/control.csv) · [Original workload output](results/upstream.csv) · [Reproduce](README.md#reproduce-the-comparison)

## Longer preallocated runs

These runs use the stock C++ header with its memory diagnostics disabled. Each producer sent 1,048,576 messages. Rates are medians of six trials. M/s means millions of successful transfers per second. Latencies are sampled end-to-end p99 in milliseconds.

| Producers / consumers | Batch | Blood M/s | C++ M/s | Blood / C++ | Blood p99 ms | C++ p99 ms |
|---|---:|---:|---:|---:|---:|---:|
| 1 / 1 | 1 | 69.80 | 19.07 | 3.66× | 2.756 | 20.736 |
| 1 / 1 | 32 | 780.37 | 183.97 | 4.24× | 0.086 | 0.006 |
| 4 / 1 | 1 | 117.66 | 106.71 | 1.10× | 26.460 | 28.480 |
| 4 / 1 | 32 | 1,026.47 | 549.02 | 1.87× | 3.403 | 5.384 |
| 1 / 4 | 1 | 8.54 | 7.14 | 1.20× | 96.931 | 15.932 |
| 1 / 4 | 32 | 277.09 | 66.16 | 4.19× | 2.023 | 0.002 |
| 4 / 4 | 1 | 36.12 | 66.04 | 0.55× | 102.964 | 28.284 |
| 4 / 4 | 32 | 1,035.29 | 484.21 | 2.14× | 3.241 | 2.015 |

In 4/4 the single-message rate difference was −45.30%. The batch difference was +113.81%. The measured batch ranges were 567–1,116 M/s for Blood and 425–542 M/s for C++. For 4/1 single messages the ranges overlapped. The 10.26% median advantage there is weak evidence. The large 1/4 batch latency difference is real in these samples. An unpaced producer can build a backlog while another queue spends much of the same workload polling empty lanes. These runs do not hold the arrival rate constant.

## Main sweep with block counts

The shorter sweep used 131,072 messages per full producer. C++ block diagnostics were enabled. The mutex queue is a Blood FIFO with one lock and a growable circular array. It provides a stronger global ordering contract. The two plots use separate scales for each batch width. The numeric labels give absolute values.

![Preallocated transfer rates](results/throughput.svg)

![Preallocated p99 latency](results/latency.svg)

| Four producers and four consumers | Blood M/s | C++ M/s | Mutex M/s | Blood p50 / p95 / p99 µs | C++ p50 / p95 / p99 µs |
|---|---:|---:|---:|---:|---:|
| One word | 28.36 | 47.78 | 8.70 | 8,696 / 15,510 / 17,364 | 3,435 / 5,922 / 6,918 |
| Batch 32 | 1,167.64 | 476.38 | 98.53 | 175 / 328 / 342 | 89 / 279 / 290 |

- **Burst growth.** Starting with zero payload blocks, 4/4 single messages reached 30.28 M/s in Blood and 106.05 M/s in C++. C++ ranged from 61.49 to 212.82 M/s. Batch 32 reversed the median ranking at 705.74 versus 429.96 M/s. The ranges overlapped. This measures fill, allocation and drain together.
- **Uneven production.** In 4/4 batch 32, Blood achieved 285.39 M/s versus 91.65 M/s. Its p99 was 355.10 µs versus 32.50 µs. Median empty polls were 353 versus 53,521.5. A high transfer rate can coexist with a long queue.
- **Empty queues.** Four idle lanes and four consumers gave 648.56 versus 875.94 million single polls/s and 696.10 versus 307.53 million bulk polls/s. Each run performed 524,288 unsuccessful calls. No transfers occurred.
- **Memory.** All three retained 16,384 block equivalents after the 4/4 drain, or 4 MiB of payload capacity. The corresponding 1-producer cases held 4,096 blocks or 1 MiB. The main 4/4 batch-32 median peak RSS was 7.13 MiB for Blood, 8.72 MiB for C++ and 6.89 MiB for the mutex. Blood's RSS difference against C++ was −18.28%. The 4/4 burst batch-32 peaks were 7.17 and 9.72 MiB for Blood and C++. These are process measurements. They include runtime, metadata, buffers and instrumentation.

## Method

Measured locally on Apple M5, 10 logical CPUs, 24 GiB, arm64 macOS 27.2.1. Blood 0.0.25 store e480e909 used release optimization level 3 and eight pool workers. Apple Clang 21.0.0 compiled C++17 at -O3 with NDEBUG and pthread support. No external service processed the data.

1. [lab.blood](../comparison/lab.blood) runs the same producer and consumer loops for all queues. Each queue receives identical sequences of 64-bit IDs and explicit producer and consumer tokens where supported. Producers use scalar calls for one word or bulk calls for 32. Consumers continuously poll, without sleeps. An unsuccessful call counts once. Bulk polls can return fewer words than requested. Blood takes from one lane per poll. C++ may search more lanes and combine results. The mutex callback returns a fixed 32-word temporary because Blood rejects mutating the captured output slice inside the callback.
2. Preallocated, skew and empty trials fill and drain the full reserve before the start gate. Blood reserves 4,096 blocks per lane in the main sweep. Upstream receives the equal total capacity in its shared pool. The mutex has equal total slots. A second barrier synchronizes the timed start. The measured interval spans the earliest post-barrier worker timestamp to the latest finish. Preallocation, token creation, worker setup, untimed prefill, sorting and teardown are excluded. The preallocated case is one concurrent pass over warmed storage. The stress tests cover repeated ring reuse.
3. The burst case creates empty payload stores and delays consumers until all producers finish. Dynamic payload allocation and mutex growth are timed. Blood directory allocation and upstream construction occur before the gate. Skew gives producer zero the full quota and the other three 1/16 each. Empty measures a fixed number of calls per consumer after prefill and drain. The full sweep crosses 1/1, 4/1, 1/4 and 4/4 with batches 1 and 32. Producer skew requires multiple producers.
4. One transfer is one successfully received message. Every timed run checks the count, ID sum and sample count. Separate correctness runs check full ID coverage, uniqueness and increasing per-consumer subsequences. A single consumer gives an exact FIFO oracle for all implementations. The Blood stress runner additionally checks every claim ticket under contention. With producers finished, an empty consumer contributes its count once. The last consumer drains the known residual. This avoids a contended message counter in the hot loop.
5. Sample every 128th ID per lane. Store the monotonic timestamp immediately before enqueue. Read it during processing of the returned buffer. At batch 32 this samples the first word of every fourth batch. Clock reads, ID generation, checksum, recording and one C ABI call per upstream operation are included. Blood can inline its own logic. These comparisons include those interface costs. They cannot identify a pure language or algorithm effect. Report the nearest-rank p50, p95 and p99 per trial, then the median of each statistic. No latency is defined for a failed poll.
6. [sweep.sh](../comparison/sweep.sh) starts a fresh process per observation to isolate peak RSS. Each cell has one discarded warm-up and six measurements. The main order covers all six permutations, with Blood preceding C++ three times and following it three times. The longer run alternates the two directly. Warm-up helps system state, with no process state shared across trials. The main sweep has 504 measurements and 84 warm-ups. The longer sweep has 96 measurements and 16 warm-ups. [Host load](results/load.csv) and [control load](results/control-load.csv) record the preflight samples and delays. Desktop activity continued. No CPU pinning or frequency control was used. Some main trials took less than a millisecond. The ranges in the [tables](results/measurements.md) show variability, without a significance claim.
7. The raw trial number zero is the warm-up. Rates use elapsed wall time. Percentage differences use 100 × (Blood median / C++ median − 1). Table rates use millions per second, raw times use nanoseconds, and raw RSS uses Darwin getrusage bytes. Peak RSS is sampled after joining, before queue destruction and percentile sorting. Blood counts published block addresses. C++ calls getMemStats after join with MCDBGQ_TRACKMEM, which adds an owner field and writes. Both retain all explicit blocks for the life of these tokens, so the retained count equals the peak payload block count here. The mutex reports final capacity divided by 32, excluding transient overlap while growing. Payload capacity excludes allocator and directory overhead. The longer control sets C++ blocks to zero as an unavailable marker. Both instrumentation and volume change in that control, so it cannot isolate either effect.

## Original runner and failure record

[upstream.csv](results/upstream.csv) contains 32 executions of the pinned [benchmarks.cpp](https://github.com/cameron314/concurrentqueue/blob/7b1c1bb6789455e210e56a28891d3925de8cfafc/benchmarks/benchmarks.cpp) workloads. The Makefile retains lines 1–24, 38–39 and 41–1843, injects the nonblocking header and appends [stock.cpp](../comparison/stock.cpp). The original runBenchmark body, traits, 64-element blocks, 2,300-item batches, int payloads and timing code stay intact. The reduced entry runs SPMC, MPSC, empty, enqueue, preallocated enqueue, preallocated bulk enqueue, bulk dequeue and heavy concurrency with 2 and 5 threads, with and without tokens. Fixed maxOps replaces calibration and ranking. It uses 150,000 iterations or 64 for the bulk cases and seed 20261229. Only the selected queue is instantiated. Some workloads sum thread times or count failed calls. For example the five-thread token MPSC case reported 600,027 operations for 600,000 messages. Do not divide these figures into the matched rates.

The first long sweep stopped at the [aggregate assertion](results/early-exit.log) after [53 completed rows](results/early-exit.csv). The old harness stopped each consumer on its first empty poll after producer completion. The [diagnostic diff](results/early-exit.patch) records that earlier code. The revised harness passed [32 full-ID trials](results/drain.csv) at 1/4 batch 32. In [control trial 5, line 55](results/control.csv), the last consumer still had **32 messages** to retrieve after every consumer had observed empty. It recovered them. This demonstrates that stopping early could omit a batch. The original failed run did not record its residual, so the exact cause of that run remains uncertain. The report excludes interrupted and superseded measurements.

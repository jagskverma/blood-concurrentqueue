# Historical performance with the C++ adapter

**Use the [native C++ audit](AUDIT.md) for the current comparison.** The 6.12× and 5.99× figures below used a C ABI call per operation and adjacent consumer tokens. The following text records that earlier experiment.

In the preallocated 4/4 adapter run, Blood transferred 284.07 million messages/s against 46.40 million/s. Sampled p99 fell to 5.32 ms against 46.80 ms. At batch 32, Blood reached 2,142.91 million messages/s against 357.79 million/s. All rates count received words exactly once.

[All measurements](results/measurements.md) · [C++ control](results/control.csv) · [Original versus optimized Blood](results/paired.csv) · [Diagnostic counters](results/profile.csv) · [Previous report](baseline/BENCHMARK.md) · [Reproduce](README.md#reproduce-the-comparison)

## Repeating the case that showed a 45% deficit

Four producers sent 1,048,576 words each to four consumers. These runs used the upstream C++ header with memory diagnostics disabled. Each value is the median of six fresh-process trials after warm-up. The earlier run is historical context. The two fresh comparisons have separate timing windows.

| Test | Single M/s | Single p99 ms | Batch 32 M/s | Batch 32 p99 ms |
|---|---:|---:|---:|---:|
| Earlier Blood | 36.12 | 102.96 | 1,035.29 | 3.24 |
| Earlier C++ | 66.04 | 28.28 | 484.21 | 2.01 |
| Fresh C++ comparison, optimized Blood | 284.07 | 5.32 | 2,142.91 | 1.14 |
| Fresh C++ comparison, C++ | 46.40 | 46.80 | 357.79 | 2.08 |
| Paired Blood comparison, original | 16.83 | 223.32 | 432.71 | 7.96 |
| Paired Blood comparison, optimized | 245.87 | 4.62 | 1,478.50 | 1.21 |

In the fresh C++ comparison, Blood achieved **6.12×** the scalar rate with **88.62% lower p99**. Batch throughput reached **5.99×** the C++ rate with 45.30% lower p99. The scalar ranges were 167.02–322.13 M/s for Blood and 35.96–52.05 M/s for C++. C++ itself ran about 30% slower than in the historical test. The host was shared and load varied. Treat the ratios as measurements of this queue and driver on this machine.

The direct paired comparison holds the code outside the queue constant. Optimized Blood had higher median throughput at both batch widths in all four topologies. The scalar p99 also fell in all four. One batch latency regression stood out. With a single producer and consumer, p99 rose from 165 to 295 µs while batch throughput rose from 434 to 640 M/s. In the fresh C++ comparison, batch p99 was higher for Blood with one producer and either one or four consumers. For example, in the 1/4 batch case, C++ recorded a median of about 1.02 million empty polls versus 1,581 for Blood. Throughput and queueing delay measure different effects.

## Why the original slowed down

The original [consumer loop](baseline/queue.blood.orig) moved to the next producer after every claim. When two consumers raced for a head, the loser immediately retried that same head. With four busy producers and four consumers, this made the readers switch lanes almost every time. Readers competed to update the same head and completion counters. A batch of 32 amortized those operations over 32 words. A scalar call paid for them on every word.

The [new loop](queue.blood) retains the successful lane for up to 2,048 scalar claims, then rotates. A bulk request returning less than a block rotates immediately. A failed head CAS moves the search to another lane. After losing a race and finding no other work, the reader yields once before retrying. An empty poll with no lost race returns directly. Each successful read still claims only its own range. There is no hidden consumer buffer. One-block reads avoid the multi-block loop.

A consumer caches the upper bound from its last acquire-load of that lane's tail. If the request fits below that bound it need not read the producer's hot tail again. The cache is safe because the head never moves backwards, tail publication is monotonic, block addresses stay valid and every claim needs a fresh successful CAS. The cursor invalidates the cache on queue or lane changes. The queue's [publication and lifetime rules](README.md#synchronization) remain in force.

The counters measure claim failures and lane changes directly. They do not measure CPU cache misses. Reduced cache-line movement is an explanation consistent with the data. The p99 sample runs from just before enqueue through receipt. Producers send as fast as possible. A slow consumer lets a backlog accumulate, so the queueing delay can change much more than the cost of a single call. These experiments measure a finite burst of work under load. They do not establish latency at a fixed arrival rate.


In [separate instrumented runs](results/profile.csv), the old queue switched producers **999.75 times per 1,000 successful scalar calls**. The new queue switched 0.39 times. Failed head CAS attempts fell from 315.96 to 1.35 per 1,000 successful calls. Each reader updates its own counters. These timings are excluded from the comparisons.

The [one-change tests](results/ablate.csv) identify the largest contributor. Restoring rotation after every scalar call, while keeping the other changes, cut the median from 284.41 to 20.75 M/s and raised p99 from 4.42 to 185.47 ms. With lane reuse enabled, removing the yield gave 173.92 M/s and 5.57 ms. Reloading the published tail on every attempt gave 167.23 M/s and 7.77 ms. The effects interact. Adding their percentages would be misleading.

## Short sweep with block diagnostics

The main sweep used 131,072 messages per full producer. The C++ memory diagnostics add a pointer and writes to each block. The Blood mutex baseline uses a single lock and a growable circular array. It provides a stronger global ordering contract. Each plot uses independent scales for the two batch widths.

![Preallocated transfer rates](results/throughput.svg)

![Preallocated p99 latency](results/latency.svg)

| Four producers and four consumers | Blood M/s | C++ M/s | Mutex M/s | Blood p50 / p95 / p99 µs | C++ p50 / p95 / p99 µs |
|---|---:|---:|---:|---:|---:|
| One word | 252.57 | 40.56 | 7.10 | 357 / 976 / 1,119 | 3,888 / 8,147 / 9,642 |
| Batch 32 | 1,977.83 | 390.36 | 87.37 | 42 / 106 / 131 | 103 / 223 / 235 |

- **Burst growth.** Starting with zero payload blocks, 4/4 scalar transfers reached 149.37 M/s in Blood and 48.27 M/s in C++. Batch 32 reached 508.00 and 279.29 M/s. This measures fill, allocation and drain together.
- **Uneven production.** In 4/4 batch 32, Blood reached 455.87 M/s versus 96.24 M/s. The p99 was worse at 175.31 µs versus 25.98 µs. Median empty calls were 515 and 42,081.5.
- **Empty polling.** At 4/4 the queues made 344.57 versus 471.51 million empty scalar calls/s. Batch polls reached 279.03 versus 149.55 million calls/s. Each run made 524,288 unsuccessful calls.
- **Memory.** All three retained 16,384 block equivalents after the 4/4 drain, or 4 MiB of payload capacity. The 4/4 batch-32 median peak RSS was 7.11 MiB for Blood, 8.72 MiB for C++ and 6.87 MiB for the mutex. These figures include runtime, metadata, buffers and instrumentation.

### Checking for batch regressions

The earlier and current short sweeps ran under different host conditions. For example, the 4/4 burst batch median fell from 705.74 to 508.00 M/s in Blood while the unchanged C++ implementation fell from 429.96 to 279.29 M/s. The [alternating comparisons](results/batches.csv) use the same short workloads and both Blood versions side by side.

All four preallocated and both skewed cases had higher median transfer rates. Three of the four burst cases improved. In the 1/1 burst, the median declined 0.10% in six runs. A [30-pair repeat](results/burst.csv) gave 492.56 M/s optimized versus 488.66 M/s original, with 16 wins for the optimized queue. These results are consistent with a tie. Empty bulk polls slowed by 18.68% at 1/1, 16.90% at 1/4 and 10.61% at 4/1. The 4/4 empty rate improved 4.08%. No transfers occur in the empty tests.

## Method

Measured locally on Apple M5, 10 logical CPUs, 24 GiB, arm64 macOS 27.2.1. Blood 0.0.25 store e480e909 used release optimization level 3 and eight pool workers. Apple Clang 21.0.0 compiled C++17 at -O3 with NDEBUG and pthread support. No external service processed the data.

1. [lab.blood](comparison/lab.blood) runs the same producer and consumer loops for all queues. Each queue receives identical sequences of 64-bit IDs and explicit producer and consumer tokens where supported. Producers use scalar calls for one word or bulk calls for 32. Consumers continuously poll, without sleeps. An unsuccessful call counts once. Bulk polls can return fewer words than requested. Blood takes from one lane per poll. C++ may search more lanes and combine results. The mutex callback returns a fixed 32-word temporary because Blood rejects mutating the captured output slice inside the callback.
2. Preallocated, skew and empty trials fill and drain the full reserve before the start gate. Blood reserves 4,096 blocks per lane in the main sweep. Upstream receives the equal total capacity in its shared pool. The mutex has equal total slots. A second barrier synchronizes the timed start. The measured interval spans the earliest post-barrier worker timestamp to the latest finish. Preallocation, token creation, worker setup, untimed prefill, sorting and teardown are excluded. The preallocated case is one concurrent pass over warmed storage. The stress tests cover repeated ring reuse.
3. The burst case creates empty payload stores and delays consumers until all producers finish. Dynamic payload allocation and mutex growth are timed. Blood directory allocation and upstream construction occur before the gate. Skew gives producer zero the full quota and the other three 1/16 each. Empty measures a fixed number of calls per consumer after prefill and drain. The full sweep crosses 1/1, 4/1, 1/4 and 4/4 with batches 1 and 32. Producer skew requires multiple producers.
4. One transfer is one successfully received message. Every timed run checks the count, ID sum and sample count. Separate correctness runs check full ID coverage, uniqueness and increasing per-consumer subsequences. A single consumer gives an exact FIFO oracle for all implementations. The Blood stress runner additionally checks every claim ticket under contention. With producers finished, an empty consumer contributes its count once. The last consumer drains the known residual. This avoids a contended message counter in the hot loop.
5. Sample every 128th ID per lane. Store the monotonic timestamp immediately before enqueue. Read it during processing of the returned buffer. At batch 32 this samples the first word of every fourth batch. Clock reads, ID generation, checksum, recording and one C ABI call per upstream operation are included. Blood can inline its own logic. These comparisons include those interface costs. They cannot identify a pure language or algorithm effect. Report the nearest-rank p50, p95 and p99 per trial, then the median of each statistic. No latency is defined for a failed poll.
6. [sweep.sh](comparison/sweep.sh) starts a fresh process per observation to isolate peak RSS. Each cell has one discarded warm-up and six measurements. The main order covers all six permutations, with Blood preceding C++ three times and following it three times. The longer run alternates the two directly. Warm-up helps system state, with no process state shared across trials. The main sweep has 504 measurements and 84 warm-ups. The longer sweep has 96 measurements and 16 warm-ups. [Host load](results/load.csv) and [control load](results/control-load.csv) record the preflight samples and delays. Desktop activity continued. No CPU pinning or frequency control was used. Some main trials took less than a millisecond. The ranges in the [tables](results/measurements.md) show variability, without a significance claim.
7. The raw trial number zero is the warm-up. Rates use elapsed wall time. Percentage differences use 100 × (Blood median / C++ median − 1). Table rates use millions per second, raw times use nanoseconds, and raw RSS uses Darwin getrusage bytes. Peak RSS is sampled after joining, before queue destruction and percentile sorting. Blood counts published block addresses. C++ calls getMemStats after join with MCDBGQ_TRACKMEM, which adds an owner field and writes. Both retain all explicit blocks for the life of these tokens, so the retained count equals the peak payload block count here. The mutex reports final capacity divided by 32, excluding transient overlap while growing. Payload capacity excludes allocator and directory overhead. The longer control sets C++ blocks to zero as an unavailable marker. Both instrumentation and volume change in that control, so it cannot isolate either effect.

The [paired sweep](results/paired.csv) builds the archived and optimized Blood implementations against the same unchanged driver and uninstrumented comparison archive. It alternates their order with 1,048,576 messages per producer, one discarded pair and six measured pairs per cell. The [profile](results/profile.csv) uses separate binaries with consumer-local counters reset after prefill. A change of producer means the current successful claim used a different lane from that consumer's preceding success. Failures count unsuccessful head CAS instructions. Both are normalized per 1,000 successful calls. All requests in that diagnostic start aligned and use fixed widths. The [one-change trials](results/ablate.csv) use the original driver with three separately compiled queue variants in rotating order alongside the optimized build. They measure the effect of each change with the others enabled. Effects can interact. Neither the profile nor the one-change trials contribute to the C++ comparison.

## Original runner and failure record

[upstream.csv](results/upstream.csv) contains 32 executions of the pinned [benchmarks.cpp](https://github.com/cameron314/concurrentqueue/blob/7b1c1bb6789455e210e56a28891d3925de8cfafc/benchmarks/benchmarks.cpp) workloads. The Makefile retains lines 1–24, 38–39 and 41–1843, injects the nonblocking header and appends [stock.cpp](comparison/stock.cpp). The original runBenchmark body, traits, 64-element blocks, 2,300-item batches, int payloads and timing code stay intact. The reduced entry runs SPMC, MPSC, empty, enqueue, preallocated enqueue, preallocated bulk enqueue, bulk dequeue and heavy concurrency with 2 and 5 threads, with and without tokens. Fixed maxOps replaces calibration and ranking. It uses 150,000 iterations or 64 for the bulk cases and seed 20261229. Only the selected queue is instantiated. Some workloads sum thread times or count failed calls. For example the five-thread token MPSC case reported 600,153 operations for 600,000 messages. Do not divide these figures into the matched rates.

The driver retains the [earlier correction to final draining](baseline/BENCHMARK.md#original-runner-and-failure-record). A warm-up in the new 4/4 skewed C++ batch sweep recovered 32 messages in that final drain. All measured runs met the count and checksum checks.

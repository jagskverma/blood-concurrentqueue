> Archived before the consumer optimization. Use the [current build instructions](../README.md).

# ConcurrentQueue in Blood

Use [queue.blood](queue.blood.orig) for a multi-producer, multi-consumer queue of 64-bit words. The [worker pool](../pool.blood) sends thousands of jobs, checks the combined sum of squares and drains all accepted work on cancellation. The product runs independently of the C++ comparison.

[Measured results and charts](BENCHMARK.md) · [All scenarios](results/measurements.md) · [Build decisions](DECISIONS.md) · [Notices](../notices/README.md) · [Project state](STATE.md)

## Build and run

Run from this directory on macOS arm64 with Blood 0.0.25 (store e480e909), Xcode command line tools and Make. Use an absolute path in BLOOD if the compiler is outside PATH. This was the local configuration.

```sh
export BLOOD="$(command -v blood)"
export BLOOD_THREADS=8
make
./build/pool demo
./build/pool cancel
make test
make tsan
make asan
```

The compiler needs no downloaded dependencies for these commands. Make sets eight pool workers for its recipes. Keep at least one slot per participant for the demonstration and tests. The demo uses three producers and four consumers. Cancellation is cooperative. Producer zero sets a shared stop flag after one third of its planned input. A producer already in a batch can finish it. Consumers examine the completed-producer count before a final scan. Job counts vary with scheduling.

## Library contract

Copy queue.blood into the consuming Blood package. Grant the three libc symbols in [package.blood](../package.blood). Provide cq.Heap at the application root. The example below shows a single lane. The [parallel example](../pool.blood) shares a read view of the queue across scoped tasks.

```blood
provide { cq.Heap } {
    let q=cq.create(1,8,1)
    let p=cq.producer(q)
    let c=cq.consumer(0)
    assert(cq.enqueue(q,mut p,42))
    assert(cq.enqueue_bulk(q,mut p,[43u64,44u64]))
    assert(cq.dequeue(q,mut c) is .Some(42))
    let dst=[0u64,0u64]
    assert(cq.dequeue_bulk(q,mut c,mut dst)==2)
    cq.destroy(move q)
}
```

- `create(streams, blocks, reserve)` sets a fixed number of producer lanes. Each lane has a directory of `blocks` entries, with `reserve` payload blocks allocated initially. Each block holds 32 words. Use positive lane and block counts, fewer than 2^48 blocks per lane and a reserve no larger than the directory.
- Get one `producer(q)` per logical stream. The token carries the queue ID and lane. Use it exclusively, with mutable access. Sequential handoff requires synchronization. The token has an atomic marker to disallow cloning. Exceeding the lane count, mixing queues, allocation failure and reaching the ticket limit trap. Tokens cannot be returned for reassignment.
- `enqueue` and `enqueue_bulk` return false on insufficient reusable space. A failed enqueue publishes nothing. An empty batch succeeds. Reuse requires a whole free block. At tail offset **d**, at most **32 × blocks − d** words fit into a single call even on a drained lane. Split larger batches. To retry safely at any offset, keep each batch at or below **32 × blocks − 31**. A stalled reader can prevent reuse.
- Each consumer owns a cursor from `consumer(first)`. The initial lane is first modulo the lane count. Each poll scans at most one round, with possible CAS retries. `dequeue` returns an option. `dequeue_bulk` copies up to the destination length from one lane and returns a count. `take` also returns the first zero-based lane ticket. A short read can leave other lanes ready. Empty polls are observations, never a shutdown protocol.
- FIFO holds per producer at claim time. Concurrent consumers can complete out of order. Independent producers have no global FIFO guarantee. There is no blocking wait, implicit registration, generic object lifetime management, dynamic directory resize or global size snapshot. The API differs from the [original queue](https://github.com/cameron314/concurrentqueue/tree/7b1c1bb6789455e210e56a28891d3925de8cfafc). In particular, upstream can grow past its reserve and its bulk dequeue can combine streams.
- `blocks(q)` counts allocated payload blocks. Join all tasks before `destroy(move q)`. Destruction consumes the linear owner and frees payloads, including unread words. External resources identified by a word remain the caller's responsibility.

### Synchronization

Only the producer writes its lane's tail. It checks every new block before publication, installs any missing address, copies the data and release-stores the new tail. Consumers acquire that tail before reading. A successful relaxed head CAS assigns a unique half-open ticket range. The CAS orders claims. The tail supplies payload visibility. Never start an enqueue at or beyond ticket 2^63. This bound prevents wrap and stale ticket reuse.

Each consumer copies before adding the number of copied words to the block's cumulative completion counter with a release read-modify-write. Before reusing generation **g**, the producer must acquire a count of **32 × g**. The release sequence covers the earlier completions, including readers that finished out of order. The head alone cannot make a block safe to overwrite. Addresses never change after installation. No live-reader reclamation or free list is required.

The API polls without waiting for data and uses no queue mutex. CAS retries, allocation, stalled readers and runtime scheduling limit progress. **No lock-free or wait-free guarantee is claimed.**

## Correctness and reproduction

[Boundary tests](../check.blood) cover empty batches, capacities of one to five blocks, partial reads, full returns, delayed reuse, failed bulk publication, wraparound across 100 laps and destruction with unread data. The stress runner encodes a producer ID, sequence and check word. It compares each sequence with the actual claim ticket plus the within-batch index. A seen array detects duplicates and missing IDs. It checks the accepted prefix after cancellation, verifies per-consumer monotonicity and compares the reduction to the closed-form sum.

```sh
timeout 90 ./build/pool stress 1 64
timeout 15 ./build/pool stress 15 1
```

The two arguments select the first seed and trial count. The seed fixes the topology, skew, batch schedule, capacity and cancellation mode. OS scheduling is uncontrolled. The runner logs the replay arguments before each trial. [Release](results/stress.log), [ThreadSanitizer](results/tsan.log) and [AddressSanitizer](results/asan.log) logs show the executed schedules. Tests detect failures on observed executions only.

## Reproduce the comparison

The following commands require Git, Apple Clang++, ar, ps, awk, sed and timeout. The first fetch needs access to GitHub. The original queue is pinned at `7b1c1bb6789455e210e56a28891d3925de8cfafc`. Make checks the commit and tracked diff before comparison builds.

```sh
make fetch
make check
make drain
make control
make bench
make report
```

The sweep scripts use a fresh process and a timeout per trial. They wait when sampled total CPU use reaches 330% or a listed competing process uses over 10%. Run the sweeps serially. Allow ps to read process names and CPU percentages. The guard cannot reserve cores or prevent jobs starting mid-trial. For a report-only rebuild, run `make report` with the saved raw, control and upstream CSVs. The report generator validates group sizes, trial IDs, message and sample counts, percentile order and block counts. See [benchmark design and interpretation](BENCHMARK.md).

For an isolated case, `timeout 25 ./build/lab 0 0 4 4 32 131072` selects queue, mode, producer count, consumer count, batch and messages per full producer. Queue IDs are Blood 0, upstream 1 and mutex 2. Mode IDs are preallocated 0, burst 1, skew 2 and empty 3. Use batch 1 or 32 and a positive multiple of 2,048 through 1,048,576. The last attempted sweep case is recorded in build/current-case.txt. The raw CSV header includes a leading trial number added by the shell.

# ConcurrentQueue state

- Native comparator audit complete on Apple M5. The Blood product and pinned upstream source remain unchanged. Upstream revision is 7b1c1bb6789455e210e56a28891d3925de8cfafc.
- Use [AUDIT.md](AUDIT.md) for current claims. The 24-round preallocated 4/4 throughput ratios were 4.93× scalar and 4.96× batch 32 against direct C++. Shared host variability was high. Native C++ won all empty-poll configurations and several growth tests.
- The audit passed boundary tests, 64 stress schedules, three 96-case driver checks and 134 native checks, also repeated under native TSan. Both sweeps completed with 828 timed trials. Saved data and summaries are in results/native. The older adapter comparison and optimization records remain available.
- Run make native-report to revalidate the data or make native-audit to repeat the experiment. CPU placement and scheduling remain uncontrolled. No lock-free or general language performance claim.

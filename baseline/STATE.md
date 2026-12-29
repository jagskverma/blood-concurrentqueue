# ConcurrentQueue state

- Implemented and verified locally on Apple M5 with Blood 0.0.25. Use the commands in README.md. The bounded library, demo and tests run independently of upstream. No publication.
- Verified boundary tests, cancellation, 64 seeded trials, 16 ThreadSanitizer and 16 AddressSanitizer trials, two 96-case comparison checks and 32 long drain regressions. One premature exit in the old C++ harness led to count-based final draining. Both sweeps passed after the change.
- Pinned 7b1c1bb6789455e210e56a28891d3925de8cfafc. Saved 32 original workload runs and 600 matched measurements plus 100 warm-ups. BENCHMARK.md and results/measurements.md contain the findings.
- Open limits include fixed lanes and capacity, single-lane bulk claims, no lock-free proof, burst variability and higher 4/4 tail latency. Re-run make control and make bench serially after queue changes, then make report. The narrative in BENCHMARK.md describes this specific run.

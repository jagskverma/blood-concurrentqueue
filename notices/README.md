# Upstream notices

The comparator uses Cameron Desrochers' ConcurrentQueue at [7b1c1bb6789455e210e56a28891d3925de8cfafc](https://github.com/cameron314/concurrentqueue/tree/7b1c1bb6789455e210e56a28891d3925de8cfafc). Keep the [header notice](HEADER.txt) and [complete upstream license](UPSTREAM.md) with comparison source and binaries. The header credits 2013–2020. The repository notice credits 2013–2016. The nonblocking header offers the Simplified BSD and Boost 1.0 alternatives. The benchmark file identifies the Simplified BSD license and credits Cameron Desrochers, 2013–2014. The adapted runner retains that notice. This project uses the Simplified BSD option.

The checkout retains all original notices. The following components stay outside both benchmark binaries and the Blood product.

| Component | Separate terms or location in comparison/upstream |
|---|---|
| Boost queue and support | Boost Software License 1.0 in benchmarks/boost/LICENSE_1_0.txt |
| Intel TBB 4.3 subset | GPL v2 with runtime exception in benchmarks/tbb/COPYING and file headers |
| dlib pipe | Davis E. King, Boost Software License per benchmarks/dlib/pipe.h |
| Blocking queue semaphore | Jeff Preshing's adapted code, zlib terms embedded in lightweightsemaphore.h |
| Relacy | Dmitry S. Vyukov, three-clause terms in tests/relacy/relacy/LICENSE |
| CDSChecker | External model checker excluded by the repository license. tests/CDSChecker/README.txt points to a separate checkout. No model checker was fetched or linked. |

The Blood code implements its own bounded algorithm. It does not include upstream source, compile the blocking queue or use a model checker.

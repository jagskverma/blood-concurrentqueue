// Included after the original runBenchmark definitions. Keep the original timing units.
int main() {
    using Q = moodycamel::ConcurrentQueue<int, Traits>;
    puts("workload,threads,tokens,max_ops,reported_operations,upstream_ms");
    for (auto b : {bench_spmc,bench_mpsc,bench_empty_dequeue,bench_only_enqueue,
                   bench_only_enqueue_prealloc,bench_only_enqueue_bulk_prealloc,
                   bench_only_dequeue_bulk,bench_heavy_concurrent}) {
        for (int t : {2,5}) for (int tok : {0,1}) {
            counter_t ops=0;
            counter_t n=(b==bench_only_enqueue_bulk_prealloc || b==bench_only_dequeue_bulk) ? 64 : 150000;
            double ms=runBenchmark<Q,int>(b,t,tok,20261229,n,5,ops);
            printf("%s,%d,%d,%llu,%llu,%.9f\n",BENCHMARK_SHORT_NAMES[b],t,tok,
                   (unsigned long long)n,(unsigned long long)ops,ms);
            fflush(stdout);
        }
    }
}

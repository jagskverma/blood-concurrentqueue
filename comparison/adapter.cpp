// Only instantiated in the comparison executable. Inspect memory after workers join.
#ifndef CQ_PLAIN
#define MCDBGQ_TRACKMEM
#endif
#include "upstream/concurrentqueue.h"
#include <cstdint>
#include <vector>

using Word = std::uint64_t;
using Q = moodycamel::ConcurrentQueue<Word>;
#ifdef CQ_ISOLATE
struct alignas(128) Consumer : moodycamel::ConsumerToken { using ConsumerToken::ConsumerToken; };
#else
using Consumer = moodycamel::ConsumerToken;
#endif
struct Test {
    Q queue;
    std::vector<moodycamel::ProducerToken> producers;
    std::vector<Consumer> consumers;
    Test(size_t p, size_t c, size_t reserve) : queue(reserve) {
        producers.reserve(p);
        consumers.reserve(c);
        for(size_t i=0;i<p;++i) producers.emplace_back(queue);
        for(size_t i=0;i<c;++i) consumers.emplace_back(queue);
    }
};
extern "C" {
Test* ref_new(Word p, Word c, Word reserve) { return new Test(p,c,reserve); }
void ref_delete(Test* t) { delete t; }
Word ref_blocks(Test* t) {
#ifdef CQ_PLAIN
    return 0; // No block observations in the uninstrumented control.
#else
    return t->queue.getMemStats().allocatedBlocks;
#endif
}
bool ref_send(Test* t, Word i, const Word* src, size_t n) {
    auto& token=t->producers[i];
    return n==1 ? t->queue.enqueue(token,*src) : t->queue.enqueue_bulk(token,src,n);
}
Word ref_poll(Test* t, Word i, Word* dst, size_t n) {
    auto& token=t->consumers[i];
    return n==1 ? t->queue.try_dequeue(token,*dst) : t->queue.try_dequeue_bulk(token,dst,n);
}
}

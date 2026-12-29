// Standalone C++17 comparator. No Blood runtime, adapter or memory diagnostics.
#include "upstream/concurrentqueue.h"
#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <memory>
#include <sys/resource.h>
#include <thread>
#include <vector>

using U = std::uint64_t;
using Counter = std::atomic<U>;
using Token = moodycamel::ConsumerToken;
struct alignas(128) Isolated : Token { using Token::Token; };
struct Longer : moodycamel::ConcurrentQueueDefaultTraits {
    static constexpr std::uint32_t EXPLICIT_CONSUMER_CONSUMPTION_QUOTA_BEFORE_ROTATE = 2048;
};
struct alignas(128) Row {
    U begin=0, end=0, got=0, sum=0, empty=0, residual=0;
    std::vector<U> latency;
};

static void check(bool ok) {
    if (!ok) { std::fputs("native validation failure\n", stderr); std::abort(); }
}
static U now() {
    using namespace std::chrono;
    return duration_cast<nanoseconds>(steady_clock::now().time_since_epoch()).count();
}
static void wait_for_all(Counter& gate) {
    gate.fetch_sub(1, std::memory_order_acq_rel);
    while (gate.load(std::memory_order_acquire)) {}
}

template<size_t B, class Consumer, class Traits, bool Sample>
void trial(U mode, U p, U c, U n, bool verify) {
    using namespace std;
    const U reserve=mode==1 ? 0 : n;
    auto jobs=[=](U i) -> U { return mode==3 ? 0 : mode==2 && i ? n/16 : n; };
    const U total=jobs(0)+(p-1)*jobs(1);
    moodycamel::ConcurrentQueue<U,Traits> queue(p*reserve);
    vector<moodycamel::ProducerToken> producers;
    vector<Consumer> consumers;
    producers.reserve(p);
    consumers.reserve(c);
    for (U i=0;i<p;++i) producers.emplace_back(queue);
    for (U i=0;i<c;++i) consumers.emplace_back(queue);
    unique_ptr<Counter[]> stamps(new Counter[p*n/128]), seen;
    for (U i=0;i<p*n/128;++i) stamps[i].store(0,memory_order_relaxed);
    if (verify) {
        seen.reset(new Counter[p*n]);
        for (U i=0;i<p*n;++i) seen[i].store(0,memory_order_relaxed);
    }
    vector<Row> rows(p+c);
    for (auto& row: rows) row.latency.reserve(p*n/128);
    alignas(128) Counter filled{p+c}, drained{p+c}, done{0}, accounted{0}, retired{0};
    vector<thread> workers;
    for (U id=0;id<p+c;++id) workers.emplace_back([&,id] {
        Row& row=rows[id];
        U v[B]={}, k=0,sum=0,empty=0;
        vector<U> last(p);
        if (id<p) {
            auto& token=producers[id];
            auto send=[&] {
                if constexpr (B==1) check(queue.enqueue(token,v[0]));
                else check(queue.enqueue_bulk(token,v,B));
            };
            const U limit=jobs(id);
            for (U i=0;i<reserve;i+=B) send();
            wait_for_all(filled);
            wait_for_all(drained);
            row.begin=now();
            for (;k<limit;k+=B) {
                U key=id*n+k;
                for (U j=0;j<B;++j) v[j]=key+j;
                if (Sample && k%128==0) stamps[key/128].store(now(),memory_order_relaxed);
                send();
            }
            done.fetch_add(1,memory_order_acq_rel);
        } else {
            Token& token=consumers[id-p];
            auto poll=[&]() -> U {
                if constexpr (B==1) return queue.try_dequeue(token,v[0]);
                else return queue.try_dequeue_bulk(token,v,B);
            };
            wait_for_all(filled);
            if (id==p) {
                U count=0;
                while (count<p*reserve) count+=poll();
                check(count==p*reserve);
            }
            wait_for_all(drained);
            row.begin=now();
            if (mode==1) while (done.load(memory_order_acquire)<p) {}
            bool final=false;
            U remaining=0;
            for (;;) {
                bool closed=done.load(memory_order_acquire)==p;
                U count=poll();
                if (!count) {
                    ++empty;
                    if (mode==3) {
                        if (empty==n) break;
                    } else if (closed) {
                        if (!final) {
                            accounted.fetch_add(k,memory_order_acq_rel);
                            if (retired.fetch_add(1,memory_order_acq_rel)+1<c) break;
                            final=true;
                            row.residual=remaining=total-accounted.load(memory_order_acquire);
                        }
                        if (!remaining) break;
                    }
                    continue;
                }
                if (final) remaining-=count;
                k+=count;
                for (U j=0;j<count;++j) {
                    U key=v[j];
                    if (verify) check(key<p*n && key%n<jobs(key/n));
                    if (Sample && key%128==0) {
                        U end=now(), start=stamps[key/128].load(memory_order_relaxed);
                        row.latency.push_back(end-start);
                    }
                    sum+=key;
                    if (verify) {
                        check(key%n>=last[key/n]);
                        last[key/n]=key%n+1;
                        check(!seen[key].fetch_add(1,memory_order_relaxed));
                    }
                }
            }
        }
        row.end=now();
        row.got=k;
        row.sum=sum;
        row.empty=empty;
    });
    for (auto& worker: workers) worker.join();
    U begin=rows.front().begin,end=0,got=0,sum=0,expected=0,empty=0,residual=0;
    vector<U> lat;
    for (U i=0;i<p+c;++i) {
        auto& row=rows[i];
        begin=min(begin,row.begin);
        end=max(end,row.end);
        if (i<p) {
            U len=jobs(i);
            expected+=len*(2*i*n+len+1)/2-len;
            if (verify) for (U j=0;j<len;++j) check(seen[i*n+j].load()==1);
        } else {
            got+=row.got;
            sum+=row.sum;
            empty+=row.empty;
            residual+=row.residual;
            lat.insert(lat.end(),row.latency.begin(),row.latency.end());
        }
    }
    check(end>begin && got==total && sum==expected && lat.size()==(Sample ? total/128 : 0));
    if (mode==3) check(empty==c*n);
    rusage usage{};
    check(!getrusage(RUSAGE_SELF,&usage));
    sort(lat.begin(),lat.end());
    auto pct=[&](U rank) -> U { return lat.empty()?0:lat[(rank*lat.size()+99)/100-1]; };
    for (U x: {mode,p,c,U(B),U(1),n,got,end-begin,empty,U(lat.size()),pct(50),pct(95),
               pct(99),U(0),U(usage.ru_maxrss)}) printf("%llu,",static_cast<unsigned long long>(x));
    printf("%llu\n",static_cast<unsigned long long>(residual));
}

template<size_t B>
void run(const char* name,U mode,U p,U c,U n,bool verify) {
    using Default = moodycamel::ConcurrentQueueDefaultTraits;
    if (!strcmp(name,"native")) trial<B,Isolated,Default,true>(mode,p,c,n,verify);
    else if (!strcmp(name,"packed")) trial<B,Token,Default,true>(mode,p,c,n,verify);
    else if (!strcmp(name,"longer")) trial<B,Isolated,Longer,true>(mode,p,c,n,verify);
    else if (!strcmp(name,"unsampled")) trial<B,Isolated,Default,false>(mode,p,c,n,verify);
    else check(false);
}

int main(int argc,char** argv) {
    if (argc==2 && !strcmp(argv[1],"check")) {
        std::fprintf(stderr,"consumer strides %zu and %zu bytes\n",sizeof(Token),sizeof(Isolated));
        for (auto name: {"native","packed","longer","unsampled"})
            for (U mode=0;mode<4;++mode) for (U p:{1,4}) for (U c:{1,4}) {
                run<1>(name,mode,p,c,8192,true);
                run<32>(name,mode,p,c,8192,true);
            }
        for (U i=0;i<4;++i) run<32>("native",0,1,4,1048576,true);
        run<1>("native",0,4,4,1048576,true);
        run<32>("native",0,4,4,1048576,true);
        return 0;
    }
    check(argc==7);
    auto arg=[&](int i) -> U { return std::strtoull(argv[i],nullptr,10); };
    U mode=arg(2),p=arg(3),c=arg(4),b=arg(5),n=arg(6);
    check(mode<4 && p && c && p<=4 && c<=4 && (b==1 || b==32) && n && n<=1048576 && n%2048==0);
    if (b==1) run<1>(argv[1],mode,p,c,n,false);
    else run<32>(argv[1],mode,p,c,n,false);
}

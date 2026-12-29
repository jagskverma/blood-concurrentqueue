BLOOD ?= blood
export BLOOD_THREADS = 8
FLAGS = --release --opt 3
BC = $(BLOOD) --db build/db build
REV = 7b1c1bb6789455e210e56a28891d3925de8cfafc
U = comparison/upstream
CFLAGS = -O3 -DNDEBUG -std=c++17 -pthread -I$(U)/benchmarks
.PHONY: all test tsan fetch pin stock check bench report
all: build/pool
build results:
	mkdir -p $@
build/pool: queue.blood pool.blood package.blood | build
	$(BC) pool.main $(FLAGS) -o $@
build/check: queue.blood check.blood package.blood | build
	$(BC) check.main $(FLAGS) -o $@
test: build/pool build/check | results
	timeout 15 build/check
	timeout 15 build/pool demo
	timeout 15 build/pool cancel
	timeout 90 build/pool stress 1 64 >results/stress.log 2>&1
	tail -2 results/stress.log
tsan: | build results
	$(BC) pool.main --tsan --opt 1 -o build/race
	timeout 150 build/race stress 1 16 >results/tsan.log 2>&1
	tail -2 results/tsan.log
fetch:
	test -d $(U)/.git || (git init $(U) && git -C $(U) fetch --depth=1 https://github.com/cameron314/concurrentqueue.git $(REV) && git -C $(U) checkout --detach FETCH_HEAD)
	$(MAKE) pin
pin:
	test "$$(git -C $(U) rev-parse HEAD)" = $(REV)
	git -C $(U) diff --exit-code HEAD
build/stock: comparison/stock.cpp $(U)/benchmarks/benchmarks.cpp | pin build
	sed -n '1,24p;38,39p;41,1843p' $(U)/benchmarks/benchmarks.cpp >build/workloads.cpp
	cat comparison/stock.cpp >>build/workloads.cpp
	clang++ $(CFLAGS) -include $(U)/concurrentqueue.h build/workloads.cpp $(U)/tests/common/systemtime.cpp $(U)/tests/common/simplethread.cpp -o $@
stock: build/stock | results
	timeout 90 build/stock >results/upstream.csv
build/lab: comparison/package.blood comparison/adapter.cpp comparison/lab.blood queue.blood $(U)/concurrentqueue.h | pin build
	mkdir -p build/runner
	clang++ $(CFLAGS) -c comparison/adapter.cpp -o build/ref.o
	ar rcs build/runner/libref.a build/ref.o
	cp queue.blood comparison/lab.blood comparison/package.blood build/runner
	cd build/runner && $(BLOOD) --db ../labdb build lab.main $(FLAGS) -o ../lab
check: build/lab | results
	timeout 60 build/lab check >results/check.log
	tail -3 results/check.log
bench: test check build/stock
	sh comparison/sweep.sh
build/report: report/*.blood | build
	cd report && $(BLOOD) --db ../build/reportdb build report.main $(FLAGS) -o ../build/report
report: build/report
	build/report

.PHONY: control asan
build/plain: comparison/package.blood comparison/adapter.cpp comparison/lab.blood queue.blood $(U)/concurrentqueue.h | pin build
	mkdir -p build/control
	clang++ $(CFLAGS) -DCQ_PLAIN -c comparison/adapter.cpp -o build/plain.o
	ar rcs build/control/libref.a build/plain.o
	cp queue.blood comparison/lab.blood comparison/package.blood build/control
	cd build/control && $(BLOOD) --db ../plaindb build lab.main $(FLAGS) -o ../plain
control: build/plain | results
	timeout 60 build/plain check >results/plain-check.log
	sh comparison/sweep.sh control
asan: | build results
	$(BC) pool.main --asan --opt 1 -o build/asan
	timeout 150 build/asan stress 1 16 >results/asan.log 2>&1
	tail -2 results/asan.log
.PHONY: drain
drain: build/plain | results
	timeout 120 build/plain drain >results/drain.csv

.PHONY: paired profile
build/original: baseline/queue.blood.orig build/plain
	mkdir -p build/orig
	cp baseline/queue.blood.orig build/orig/queue.blood
	cp comparison/lab.blood comparison/package.blood build/control/libref.a build/orig
	cd build/orig && $(BLOOD) --db ../origdb build lab.main $(FLAGS) -o ../original
paired: build/original | results
	timeout 60 build/original check >build/original-check.log
	timeout 60 build/plain check >results/plain-check.log
	sh comparison/sweep.sh paired
profile: build/plain | results
	BLOOD="$(BLOOD)" sh comparison/profile.sh
	sh comparison/sweep.sh profile
.PHONY: ablate
ablate: build/plain | results
	BLOOD="$(BLOOD)" sh comparison/diagnostics/ablate.sh
	sh comparison/sweep.sh ablate
.PHONY: batches burst
batches burst: build/original | results
	timeout 60 build/original check >build/original-check.log
	timeout 60 build/plain check >results/plain-check.log
	sh comparison/sweep.sh $@

.PHONY: native-check native-audit native-report
build/native: comparison/native.cpp $(U)/concurrentqueue.h | pin build
	clang++ $(CFLAGS) $< -o $@
build/isolated: build/plain | build
	mkdir -p build/isolated-src
	clang++ $(CFLAGS) -DCQ_PLAIN -DCQ_ISOLATE -c comparison/adapter.cpp -o build/isolated.o
	ar rcs build/isolated-src/libref.a build/isolated.o
	cp queue.blood comparison/lab.blood comparison/package.blood build/isolated-src
	cd build/isolated-src && $(BLOOD) --db ../isolateddb build lab.main $(FLAGS) -o ../isolated
build/unsampled: build/plain | build
	mkdir -p build/unsampled-src
	cp queue.blood comparison/package.blood build/control/libref.a build/unsampled-src
	sed -e 's/if k%128==0 {/if false {/' -e 's/if key%128==0 {/if false {/' -e 's/lat.len()!=total\/128/lat.len()!=0/' comparison/lab.blood >build/unsampled-src/lab.blood
	cd build/unsampled-src && $(BLOOD) --db ../unsampleddb build lab.main $(FLAGS) -o ../unsampled
native-check: build/native build/isolated build/unsampled build/check build/pool
	timeout 15 build/check
	timeout 90 build/pool stress 1 64 >build/native-stress.log 2>&1
	timeout 90 build/plain check >build/native-plain.log
	timeout 90 build/isolated check >build/native-isolated.log
	timeout 90 build/unsampled check >build/native-unsampled.log
	timeout 120 build/native check >build/native-check.log
	wc -l build/native-*.log
native-audit: native-check | results
	sh comparison/audit.sh
	sh comparison/audit.sh sampling
	$(MAKE) native-report
build/native-report: audit-report/*.blood | build
	cd audit-report && $(BLOOD) --db ../build/native-reportdb build report.main $(FLAGS) -o ../build/native-report
native-report: build/native-report
	build/native-report

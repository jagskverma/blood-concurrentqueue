#!/bin/sh
# Run from the project root after make build/plain. No changes to the timing driver.
set -eu
export BLOOD_THREADS=8
mkdir -p build/isolate
cp comparison/lab.blood comparison/package.blood build/control/libref.a build/isolate
for name in rotate retry reload; do
    case "$name" in
        rotate) edit='s/token.run>=2048/token.run>=1/' ;;
        retry) edit='/let _=Heap.backoff()/d' ;;
        reload) edit='s/if h+dst.len()>token.end { token.end=l.tail.value.load(.Acquire) }/token.end=l.tail.value.load(.Acquire)/' ;;
    esac
    sed "$edit" queue.blood >build/isolate/queue.blood
    if cmp -s queue.blood build/isolate/queue.blood; then exit 1; fi
    (cd build/isolate && "$BLOOD" --db ../isolatedb build lab.main --release --opt 3 -o "../$name")
    timeout 60 "build/$name" check >"build/$name-check.log"
done

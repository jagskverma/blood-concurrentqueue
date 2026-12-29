#!/bin/sh
# One fresh process per cell for a meaningful process high-water mark.
set -eu
export BLOOD_THREADS=8 LC_ALL=C
mkdir -p results
file=raw
load=results/load.csv
modes="0 1 2 3"
runner=build/lab
n=131072
orders="012 012 210 201 102 120 021"
suffix=
prefix=
if [ "${1:-}" != "" ]; then
    file=$1
    case "$file" in
        control) ;;
        paired|ablate|batches|burst) prefix=revision, ;;
        profile) prefix=revision,; suffix=,lost_cas,lane_changes ;;
        *) exit 2 ;;
    esac
    load="results/$file-load.csv"
    modes=0
    runner=build/plain
    n=1048576
    orders="01 01 10 01 10 01 10"
    if [ "$file" = ablate ]; then orders="0123 0123 3210 1032 2301 2031 1302"; fi
    if [ "$file" = batches ]; then modes="0 1 2 3"; n=131072; fi
    if [ "$file" = burst ]; then
        modes=1
        n=131072
        orders=01
        for round in 1 2 3 4 5; do orders="$orders 01 10 01 10 01 10"; done
    fi
fi
quiet() {
    while :; do
        ps -A -o pcpu=,ucomm= >build/load.txt
        if awk '{total+=$1}
          $1>10 && $2~/^(lab|plain|original|delbench|paired-run|bench|compare|perf|fair|stock|flat|xcodebuild|blood|clang|clang\+\+)$/ {busy=1}
          END {printf "%.1f,%d\n",total,busy; exit !(total>0 && total<330 && !busy)}' build/load.txt >>"$load"
        then return; fi
        sleep 3
    done
}
echo 'cpu_percent,other_busy' >"$load"
if [ "$file" = raw ]; then
    quiet
    timeout 90 build/stock >build/stock.csv
    mv build/stock.csv results/upstream.csv
fi
echo "trial,${prefix}mode,producers,consumers,batch,kind,n,messages,ns,empty_polls,samples,p50_ns,p95_ns,p99_ns,blocks,rss_bytes,final_drain$suffix" >"build/$file.csv"
for mode in $modes; do
    for p in 1 4; do
        # A single producer cannot be skewed against its peers.
        if [ "$mode:$p" = 2:1 ]; then continue; fi
        for c in 1 4; do
            for b in 1 32; do
                if [ "$file" = burst ] && [ "$p$c/$b" != 11/32 ]; then continue; fi
                if [ "$file" = batches ] && [ "$b" = 1 ]; then continue; fi
                if [ "$file" = profile ] && [ "$p$c" != 44 ]; then continue; fi
                if [ "$file" = ablate ] && [ "$p$c/$b" != 44/1 ]; then continue; fi
                echo "mode=$mode $p x $c batch=$b" >&2
                trial=0
                for order in $orders; do
                    quiet
                    while [ -n "$order" ]; do
                        rest=${order#?}
                        kind=${order%"$rest"}
                        revision=
                        if [ "$file" = ablate ]; then
                            case "$kind" in
                                0) name=plain ;;
                                1) name=rotate ;;
                                2) name=retry ;;
                                3) name=reload ;;
                            esac
                            runner=build/$name
                            revision="$name,"
                            kind=0
                        elif [ -n "$prefix" ]; then
                            if [ "$kind" = 0 ]; then name=original; runner=build/original
                            else name=optimized; runner=build/plain; fi
                            if [ "$file" = profile ]; then runner=build/profile-$name; fi
                            revision="$name,"
                            kind=0
                        fi
                        echo "trial=$trial queue=$kind n=$n runner=$runner" >build/current-case.txt
                        row=$(timeout 25 "$runner" "$kind" "$mode" "$p" "$c" "$b" "$n")
                        printf '%s,%s\n' "$trial" "$revision$row" >>"build/$file.csv"
                        order=$rest
                    done
                    trial=$((trial+1))
                done
            done
        done
    done
done
mv "build/$file.csv" "results/$file.csv"

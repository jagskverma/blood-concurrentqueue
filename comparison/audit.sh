#!/bin/sh
# Run only after native-check. Keep historical CSVs intact.
set -eu
export BLOOD_THREADS=8 LC_ALL=C
dir=results/native
mkdir -p "$dir"
csv=build/audit.csv
load=build/audit-load.csv
echo 'trial,method,mode,producers,consumers,batch,kind,n,messages,ns,empty_polls,samples,p50_ns,p95_ns,p99_ns,blocks,rss_bytes,final_drain' >"$csv"
echo 'group,cpu_percent,other_busy' >"$load"
quiet() {
    while :; do
        ps -A -o pcpu=,ucomm= >build/audit-cpu.txt
        if awk -v group="$group" '{total+=$1}
          $1>10 && $2~/^(native|lab|plain|original|delbench|limit1024|paired-run|bench|compare|perf|fair|stock|flat|xcodebuild|blood|clang|clang\+\+)$/ {busy=1}
          END {printf "%s,%.1f,%d\n",group,total,busy; exit !(total>0 && total<330 && !busy)}' build/audit-cpu.txt >>"$load"
        then return; fi
        sleep 3
    done
}
series() {
    trial=0
    for order in "$@"; do
        group=$n-$mode-$p-$c-$b-$trial-$order
        quiet
        while [ -n "$order" ]; do
            rest=${order#?}
            runner=native
            case ${order%"$rest"} in
                B) method=blood; runner=plain; arg=0 ;;
                A) method=adapter; runner=plain; arg=1 ;;
                I) method=isolated; runner=isolated; arg=1 ;;
                N) method=native; arg=native ;;
                P) method=packed; arg=packed ;;
                L) method=longer; arg=longer ;;
                U) method=blood-no-clock; runner=unsampled; arg=0 ;;
                V) method=native-no-clock; arg=unsampled ;;
                *) exit 2 ;;
            esac
            echo "$group $method" >build/audit-case.txt
            row=$(timeout 25 build/"$runner" "$arg" "$mode" "$p" "$c" "$b" "$n")
            printf '%s,%s,%s\n' "$trial" "$method" "$row" >>"$csv"
            order=$rest
        done
        trial=$((trial+1))
    done
}
n=1048576 mode=0
if [ "${1:-}" = sampling ]; then
    p=4 c=4
    for b in 1 32; do
        echo "sampling sensitivity batch $b"
        # All 24 permutations in six blocks. Each method occupies each position once per block.
        series BNUV BNUV NUVB UVBN VBNU BNVU NVUB VUBN UBNV BUNV UNVB NVBU VBUN BUVN UVNB VNBU NBUV BVNU VNUB NUBV UBVN BVUN VUNB UNBV NBVU
    done
    mv "$csv" "$dir/sampling.csv"
    mv "$load" "$dir/sampling-load.csv"
    exit 0
fi
for p in 4 1; do
    for c in 4 1; do
        for b in 1 32; do
            echo "long $p/$c batch $b"
            if [ "$p$c" = 44 ]; then
                # Balanced six-way order, repeated with a shifted start.
                series BANIPL BALNPI ANBILP NIAPBL IPNLAB PLIBNA LBPAIN IPNLAB PLIBNA LBPAIN BALNPI ANBILP NIAPBL
                series UV UV VU UV VU UV VU UV VU UV VU UV VU
            else
                series BAN BAN NAB ABN NBA BNA ANB
            fi
        done
    done
done
n=131072
for mode in 0 1 2 3; do
    echo "short mode $mode"
    for p in 1 4; do
        if [ "$mode:$p" = 2:1 ]; then continue; fi
        for c in 1 4; do
            for b in 1 32; do series BN BN NB BN NB BN NB; done
        done
    done
done
mv "$csv" "$dir/raw.csv"
mv "$load" "$dir/load.csv"

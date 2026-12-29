#!/bin/sh
# Isolated, instrumented copies only. Instrumentation changes the cost of a claim.
set -eu
mkdir -p build/profile
cp build/control/libref.a comparison/package.blood build/profile/
sed -e 's/struct Data {/struct Data { lost:u64, switches:u64,/' \
    -e 's/rows.push(Data {/rows.push(Data { lost:0,switches:0,/' \
    -e '/if mode==1 { while done/i\
            t.lost=0; t.switches=0; t.previous=0
' -e '175i\
            dst[0].lost=t.lost; dst[0].switches=t.switches
' -e '/^    let total=0u64/i\
    let losses=0u64; let changes=0u64
' -e '/empty+=rows\[i\].empty/a\
            losses+=rows[i].lost; changes+=rows[i].switches
' -e 's/\${residual.load(.Relaxed)}/${residual.load(.Relaxed)},$losses,$changes/' comparison/lab.blood >build/profile/lab.blood
for version in original optimized; do
    src=queue.blood
    if [ "$version" = original ]; then src=baseline/queue.blood.orig; fi
    sed -e 's/priv cursor:u64/pub lost:u64, pub switches:u64, pub previous:u64, priv cursor:u64/' \
        -e 's/Consumer { cursor:first/Consumer { lost:0,switches:0,previous:0,cursor:first/' \
        -e 's/claim(l:Lane,mut dst/claim(l:Lane,mut token:Consumer,mut dst/' \
        -e 's/claim(q.lanes\[j\],mut dst/claim(q.lanes[j],mut token,mut dst/' \
        -e '/h=seen/i\
        token.lost+=1
' -e 's/if !won {/if !won { token.lost+=1;/' \
        -e 's/if n.count!=0 {/if n.count!=0 { record(mut token,j);/' \
        -e 's/if r.count!=0 {/if r.count!=0 { record(mut token,j);/' "$src" >build/profile/queue.blood
    cat >>build/profile/queue.blood <<'BLOOD'

priv fn record(mut token:Consumer,j:u64) {
    if token.previous!=0 && token.previous!=j+1 { token.switches+=1 }
    token.previous=j+1
}
BLOOD
    (cd build/profile && "$BLOOD" --db ../profiledb build lab.main --release --opt 3 -o "../profile-$version")
    timeout 60 "build/profile-$version" check >"build/profile-$version.log"
done

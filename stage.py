#!/usr/bin/env python3
"""stage.py OUT SRC LISTS DEST: copy each module named in LISTS/<partition>/modules.list to DEST/<partition>/. Two different files with one name are an error."""
import os, shutil, sys
OUT, SRC, LISTS, DEST = sys.argv[1:5]
# superseded copies kept in the kernel repository; nothing builds them, this keeps leftovers out
OLD = ('/video-driver/', '/video-driver-vendor/', '/graphics-kernel/', '/graphics-kernel-vendor/', '/xiaomi-hw/gsim/')
have = {}
for top in (OUT, SRC):
    for w, ds, fs in os.walk(top):
        ds[:] = [d for d in ds if d not in ('source', '.git')]
        for f in fs:
            p = os.path.join(w, f)
            if not f.endswith('.ko') or os.path.islink(p) or any(o in p[len(top):] for o in OLD):
                continue
            n = {'wlan.ko': 'qca_cld3_wlan.ko'}.get(f, f)
            if n in have and open(have[n], 'rb').read() != open(p, 'rb').read():
                sys.exit('two different %s: %s %s' % (n, have[n], p))
            have[n] = p
for part in ('vendor_ramdisk', 'vendor_dlkm', 'system_dlkm'):
    names = open(os.path.join(LISTS, part, 'modules.list')).read().split()
    miss = [n for n in names if os.path.basename(n) not in have]
    if miss:
        sys.exit('%s: not built: %s' % (part, ' '.join(miss)))
    for n in names:
        d = os.path.join(DEST, part, n)
        os.makedirs(os.path.dirname(d), exist_ok=True)
        shutil.copyfile(have[os.path.basename(n)], d)
    print('staged', part, len(names))

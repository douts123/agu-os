#!/usr/bin/env python3
"""select-modules.py <modroot> <files.list> <extra-root> <report>

All modules come from our build tree. The ISO carries the same module
families as SliTaz's stock core ISO (linux-lts + -fs -gpu -hw -input -net
-sound -storage -wireless), now rebuilt, plus the virtio console the CI
self-test talks through. Every other module of the build (media/TV/webcam,
-extra, -crypto, -virt, -wireless-extra) is moved to <extra-root>, which is
published separately (modules-extra) so nothing is lost.
A module the stock packages never had (new in our config) stays on the ISO.
"""
import os, re, shutil, sys

modroot, files_list, extra_root, report = sys.argv[1:5]
ON_ISO = {'linux-lts', 'linux-lts-fs', 'linux-lts-gpu', 'linux-lts-hw', 'linux-lts-input',
          'linux-lts-net', 'linux-lts-sound', 'linux-lts-storage', 'linux-lts-wireless'}
EXTRA_KEEP = ('kernel/drivers/virtio/', 'kernel/drivers/char/virtio_console.ko')

owner = {}
pat = re.compile(r'/lib/modules/6\.12\.115-slitaz/(kernel/.*\.ko)(\.xz)?$')
with open(files_list, errors='replace') as f:
    for line in f:
        pkg, _, path = line.rstrip('\n').partition(': ')
        m = pat.match(path)
        if m:
            owner[m.group(1)] = pkg

kept = moved = new = 0
ksize = msize = 0
per_pkg = {}
new_list = []
for dirpath, _, files in os.walk(modroot):
    for fn in files:
        if not fn.endswith('.ko.xz'):
            continue
        full = os.path.join(dirpath, fn)
        rel = os.path.relpath(full, modroot)          # kernel/..../x.ko.xz
        key = rel[:-3]
        pkg = owner.get(key)
        size = os.path.getsize(full)
        if pkg is None:
            new += 1; new_list.append(rel)
        keep = pkg is None or pkg in ON_ISO or rel.startswith(EXTRA_KEEP)
        per_pkg.setdefault((pkg or '(new)', keep), [0, 0])
        per_pkg[(pkg or '(new)', keep)][0] += 1
        per_pkg[(pkg or '(new)', keep)][1] += size
        if keep:
            kept += 1; ksize += size
        else:
            dst = os.path.join(extra_root, rel)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            shutil.move(full, dst)
            moved += 1; msize += size

with open(report, 'w') as r:
    r.write(f"on ISO : {kept} modules, {ksize/1048576:.1f} MiB (.ko.xz)\n")
    r.write(f"extra  : {moved} modules, {msize/1048576:.1f} MiB (.ko.xz), not on the ISO\n")
    r.write(f"new    : {new} modules not in any stock package (kept on ISO)\n\n")
    r.write("stock family                 where   count   MiB\n")
    for (pkg, keep), (n, s) in sorted(per_pkg.items(), key=lambda x: -x[1][1]):
        r.write(f"{pkg:28s} {'ISO' if keep else 'extra':6s} {n:6d} {s/1048576:6.1f}\n")
    if new_list:
        r.write("\nnew modules:\n" + "\n".join(sorted(new_list)) + "\n")
print(open(report).read())

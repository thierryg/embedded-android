"""rzip.py - list or extract members of a remote ZIP with ranged GET requests.
usage: rzip.py URL ls [REGEX] | rzip.py URL get OUTDIR REGEX | rzip.py URL off REGEX"""
import sys, re, os, struct, zlib, subprocess, pickle, hashlib
url, cmd = sys.argv[1:3]
def rng(a, b, out=None):
    c = ['curl', '-sSfL', '--retry', '4', '-m', '1800', '-r', f'{a}-{b}', url]
    if out: subprocess.run(c + ['-o', out], check=True); return
    return subprocess.run(c, check=True, capture_output=True).stdout
def size():
    r = subprocess.run(['curl', '-sSfL', '-r', '0-0', '-D', '-', '-o', '/dev/null', url], capture_output=True, text=True, check=True).stdout
    return int(re.findall(r'(?i)content-range: bytes 0-0/(\d+)', r)[-1])
cache = os.path.join(os.path.dirname(os.path.abspath(__file__)), hashlib.md5(url.encode()).hexdigest() + '.pickle')
if os.path.exists(cache): ents = pickle.load(open(cache, 'rb'))
else:
    n = size(); tail = rng(max(0, n - 70000), n - 1); i = tail.rfind(b'PK\5\6')
    cnt, csz, coff = struct.unpack('<HII', tail[i+10:i+20])
    j = tail.rfind(b'PK\6\6')
    if j >= 0 and (coff == 0xffffffff or cnt == 0xffff): cnt, csz, coff = struct.unpack('<QQQ', tail[j+32:j+56])
    cd = rng(coff, coff + csz - 1); p = 0; ents = []
    while p < len(cd) and cd[p:p+4] == b'PK\1\2':
        meth = struct.unpack('<H', cd[p+10:p+12])[0]; crc, c, u, nl, el, cl = struct.unpack('<IIIHHH', cd[p+16:p+34]); off = struct.unpack('<I', cd[p+42:p+46])[0]
        name = cd[p+46:p+46+nl].decode(); ex = cd[p+46+nl:p+46+nl+el]; q = 0
        while q + 4 <= len(ex):
            t, l = struct.unpack('<HH', ex[q:q+4]); v = ex[q+4:q+4+l]
            if t == 1:
                k = 0
                if u == 0xffffffff: u = struct.unpack('<Q', v[k:k+8])[0]; k += 8
                if c == 0xffffffff: c = struct.unpack('<Q', v[k:k+8])[0]; k += 8
                if off == 0xffffffff: off = struct.unpack('<Q', v[k:k+8])[0]
            q += 4 + l
        ents.append((name, meth, c, u, off)); p += 46 + nl + el + cl
    pickle.dump(ents, open(cache, 'wb'))
rx = re.compile(sys.argv[-1] if len(sys.argv) > (3 if cmd != 'get' else 4) else '')
tot = 0
for name, meth, c, u, off in ents:
    if not rx.search(name): continue
    if cmd == 'ls': print(f'{u:12d} {c:12d} {meth} {name}'); tot += c; continue
    h = rng(off, off + 29); nl, el = struct.unpack('<HH', h[26:30]); d = off + 30 + nl + el
    if cmd == 'off': print(name, 'data offset', d, 'size', u); continue
    if '..' in name.split('/') or name.startswith('/') or name.endswith('/'): continue
    out = os.path.join(sys.argv[3], name); os.makedirs(os.path.dirname(out), exist_ok=True)
    if u == 0: open(out, 'wb').close(); continue
    rng(d, d + c - 1, out + '.part')
    with open(out + '.part', 'rb') as f, open(out, 'wb') as g:
        z = zlib.decompressobj(-15) if meth == 8 else None
        while b := f.read(1 << 20): g.write(z.decompress(b) if z else b)
        if z: g.write(z.flush())
    os.unlink(out + '.part'); assert os.path.getsize(out) == u, name; print(u, name)
if cmd == 'ls': print(tot, 'compressed bytes')

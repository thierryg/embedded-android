"""steps.py: count the build steps of a verbose build log by category, such as compile, link or dex."""
import gzip,re,collections,sys
c=collections.Counter(); ex={}
pat=re.compile(r'^\[(\d+)/(\d+)\] (.*)')
rules=[('write a file from the analysis',r"toybox echo -e -n|cmp -s out/soong/raw-"),
('license metadata',r'build_license_metadata|compliance'),
('copy into an install or staging directory, link',r'^(if ! )?(rm -f|prebuilts/build-tools/path/linux-x86/rm -r?f) \S+ && (mkdir[^&]*&& )?\S*(cp|ln|touch) '),
('compile C, C++, assembly',r'clang(\+\+)? .*-c '),('link C, C++',r'bin/clang\+\+ '),('archive .a',r'llvm-ar'),
('table of contents of .so, .jar',r'toc\.sh|ijar|toc '),('ABI dumps and checks',r'header-abi'),('strip symbols',r'soong_strip'),
('Rust: bindgen',r'bin/bindgen'),('Rust: rustc, clippy, rustdoc',r'rustc|clippy-driver|rustdoc'),
('AIDL',r'bin/aidl '),('aconfig',r'bin/aconfig'),('protoc',r'aprotoc'),('other generators (sbox)',r'bin/sbox '),
('Java headers (turbine)',r'turbine'),('kotlinc',r'kotlinc|K2JVMCompiler'),('javac',r'soong_javac_wrapper|/javac '),
('D8, R8',r'com\.android\.tools\.r8|bin/d8|bin/r8|r8-compat|/d8 |/r8 '),('metalava (API stubs, checks)',r'metalava'),
('aapt2, manifests',r'aapt2|manifest_fixer|manifest-merger|ManifestMerger'),('Android lint',r'lint'),('zip, jar',r'soong_zip|merge_zips|zip2zip|zipsync|zipalign|signapk|/jar '),
('dex2oat',r'dex2oat|dexpreopt'),('APEX',r'apexer'),('Go',r'prebuilts/go/'),('sepolicy',r'checkpolicy|secilc|sepolicy|version_policy'),('images',r'build_image|mkfs|avbtool|mkbootimg|lpmake|build_super')]
rules=[(n,re.compile(p)) for n,p in rules]
n=0;f=l=None
for line in gzip.open('verbose.log.gz','rt',errors='replace'):
    m=pat.match(line)
    if not m: continue
    n+=1; l=m
    if f is None: f=m
    for name,p in rules:
        if p.search(m[3]): c[name]+=1; ex.setdefault(name,m[3][:150]); break
    else: c['other']+=1; ex.setdefault('other%d'%(c['other']//900),m[3][:200])
print(n)
for k,v in c.most_common(): print(v,k,'|',ex.get(k,'')[:140])
for k in ex:
    if k.startswith('other'): print(k,ex[k])

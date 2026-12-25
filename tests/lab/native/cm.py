"""cm.py: summarize VINTF compatibility matrices: level, HAL counts by format, and kernel versions."""
import sys,glob,re,xml.etree.ElementTree as E
for f in sorted(glob.glob(sys.argv[1]+"/compatibility_matrix.*.xml")):
    r=E.parse(f).getroot(); d={}
    for h in r.findall("hal"):
        d.setdefault(h.get("format","hidl"),set()).add(h.findtext("name"))
    k=[ (k.get("version")) for k in r.findall("kernel")]
    print(f.split("/")[-1], r.get("level"), {a:len(b) for a,b in d.items()}, sorted(d.get("hidl",[]))[:12], sorted(set(k)), sorted(d.get("native",[])))

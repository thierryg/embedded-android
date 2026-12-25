# check all the leaves of the hash tree of system: how long does it take?
import os
HOME = os.path.expanduser('~'); REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../..'))
LAB = os.environ.get('LAB', HOME + '/android-lab')
import hashlib, importlib.util, sys, time
P=REPO + "/examples/09-images/aimg.py"; I=LAB + "/w/cvd/super.img"
salt=bytes.fromhex("cd7ff2155ea590edd8906c3de2614443ffc04c7d9b852534fa3b0bb81a467f0f")
base=575488*512; n=286392; t=time.time(); bad=0
with open(I,"rb") as d, open(I,"rb") as h:
    d.seek(base); h.seek(base+(n+1+18)*4096)
    want=b""
    for i in range(n):
        if i%128==0: want=h.read(4096)
        if hashlib.sha256(salt+d.read(4096)).digest()!=want[i%128*32:i%128*32+32]: bad+=1
print(n,"blocks",bad,"bad",round(time.time()-t,1),"s")

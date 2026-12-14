"""Generate tiling microstructure data for the ship PBR shader from seed 703.
    Red: pigment and machining variation. Green: abrasions. Blue: fine-grain bump.
    Uses no photographs, base textures or online inputs.
"""
import numpy as np
from pathlib import Path
import zlib, struct
N = 1024
rng = np.random.default_rng(703)

def value_noise(w,h=None):
    h = h or w
    f = rng.standard_normal((h,w)).astype(np.float32)
    def coord(n):
        u = np.arange(N,dtype=np.float32)*n/N
        i = u.astype(int)
        t = u-i
        return i, (i+1)%n, t*t*(3-2*t)
    a,b,k=coord(w)
    c,d,q=coord(h)
    mix=f[:,a]*(1-k)+f[:,b]*k
    return mix[c,:]*(1-q[:,None])+mix[d,:]*q[:,None]

def encode(data):
    def chunk(name,src):
        return struct.pack(">I",len(src))+name+src+struct.pack(">I",zlib.crc32(name+src))
    return (b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack(">2I5B",N,N,8,2,0,0,0))+
        chunk(b'IDAT',zlib.compress(b''.join(b'\x00'+row.tobytes() for row in data)))+chunk(b'IEND',b''))
cloud = sum(value_noise(2**i)*(1.-i*.065) for i in range(2,10))
grain = value_noise(N)
brush = value_noise(11,N)*0.55+value_noise(256,1024)*0.3+grain*0.49
scuff = np.zeros((N,N))
for n in range(390):
    x,y = rng.uniform(0,N,size=2)
    angle = rng.uniform(-1.7,1.7)
    for i in range(rng.integers(1,7)):
        length = min(142,max(3,int(rng.exponential(22))))
        t = np.arange(length)
        q = angle+rng.normal()*0.019
        u = (x+np.cos(q)*t+rng.normal()*3).astype(int)%N
        v = (y+np.sin(q)*t+rng.normal()*3).astype(int)%N
        scuff[v,u] += rng.uniform(0.21,0.96)*np.sin(np.pi*t/length)**0.6
scuff = scuff*0.65+sum(np.roll(scuff,s,axis=a)*0.15 for a in (0,1) for s in (-1,1))
scuff += np.maximum(0,grain-1.76)*0.28
r=0.507+cloud*0.107+value_noise(28,112)*0.045
g=scuff*(0.8+cloud*.096)
b=0.50+brush*0.208+value_noise(384)*.062
fields=np.stack((r,g,b),axis=-1)
target = Path(__file__).resolve().parents[1]/'game'/'models'/'alloy_fields.png'
target.write_bytes(encode(np.clip(fields*255,0,255).astype(np.uint8)))


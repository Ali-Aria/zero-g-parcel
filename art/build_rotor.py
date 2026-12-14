"""Three-arm transfer gate. Rebuild only rotor.blend and rotor.glb in Blender."""
from pathlib import Path
from runpy import run_path
from math import cos, sin, radians

lib=run_path(str(Path(__file__).resolve().with_name("build_models.py")))
Part, Vector, ID, rot, save = (lib[n] for n in ("Part","Vector","ID","rot","save"))
lib["palette"].update({
    "forged": ("354756",.67,.34,0),
    "chrome": ("a4b4bf",.72,.29,0),
    "warning": ("f27621",.25,.4,0),
    "stripe": ("f9eacf",.14,.4,0),
    "beacon": ("ffae31",.04,.23,3.1),
})
lib["reset"]()

def sector(p,m,rin,rout,z,d,bevel,n=120,a=0,sweep=360,R=ID):
    """Extrude a chamfered annulus or a capped segment."""
    lo,hi=z-d/2,z+d/2
    c=bevel
    profile=[(rin+c,lo),(rout-c,lo),(rout,lo+c),(rout,hi-c),
             (rout-c,hi),(rin+c,hi),(rin,hi-c),(rin,lo+c)] if c else [
             (rin,lo),(rout,lo),(rout,hi),(rin,hi)]
    k=len(profile)
    vs,fs=[],[]
    full=sweep==360
    for i in range(n if full else n+1):
        angle=radians(a+sweep*i/n)
        for r,h in profile:
            vs.append(Vector((r*cos(angle),r*sin(angle),h)))
    for i in range(n):
        t=(i+1)*k%len(vs)
        for j in range(k):
            l=(j+1)%k
            fs.append((i*k+j,t+j,t+l,i*k+l))
    if not full:
        fs.extend([tuple(range(k)),tuple(reversed(range(n*k,n*k+k)))])
    p.add(vs,fs,m,(0,0,0),R)

class Surface:
    def __init__(self,p,R):
        self.p=p
        self.R=R
    def box(self,m,x,y,z,w,h,d,b=0,c=0,angle=0):
        self.p.box(m,self.R @ Vector((x,y,z)),(w,h,d),b,c,self.R @ rot(angle),1)
    def disc(self,m,x,y,z,w,d,n=8,b=0):
        self.p.disc(m,self.R @ Vector((x,y,z)),w,d,b,self.R,n)
    def cap(self,x,y,z,size):
        self.disc("ink",x,y,z,size,.022)
        self.disc("chrome",x,y,z+.013,size*.66,.016,6)
    def panel(self,m,x,y,z,shape,d=.012):
        self.p.shape(m,self.R @ Vector((x,y,z)),shape,d,R=self.R)

rim=Part("Circular_drive")
sector(rim,"forged",5.2,5.7,0,.756,.044,144)
for face in [ID,rot(180,"X")]:
    sector(rim,"chrome",5.2,5.28,.337,.157,0,144,R=face)
    sector(rim,"ink",5.31,5.638,.388,.046,0,72,R=face)
    sector(rim,"chrome",5.639,5.688,.378,.049,0,72,R=face)
    for i in range(18):
        axis=face @ rot(i*20)
        s=Surface(rim,axis)
        sector(rim,"warning" if i%3==0 else "alloy",5.336,5.604,.408,.068,
               .012,7,-9.61,19.22,axis)
        if i%3:
            sector(rim,"ink",5.393,5.547,.446,.022,0,6,-6.45,12.9,axis)
            sector(rim,"beacon",5.44,5.5,.46,.015,0,5,-5.61,11.22,axis)
        else:
            for j in range(-3,4):
                s.box("ink",5.465-.004*j*j,j*.169,.448,.183,.087,.014,angle=29)
        for j in (-1,1):
            s.disc("ink",5.41,j*.768,.446,.065,.014,6)
rim.finish()

hub=Part("Drive_hub")
hub.disc("ink",(0,0,0),2.08,.848,0,n=72)
for face in [ID,rot(180,"X")]:
    h=Surface(hub,face)
    h.disc("chrome",0,0,.397,2.01,.103,64,.017)
    h.disc("forged",0,0,.44,1.818,.047,48,0)
    h.disc("ink",0,0,.455,1.323,.036,48,0)
    h.disc("warning",0,0,.464,1.197,.043,12,.009)
    h.disc("ink",0,0,.482,.75,.023,12,.007)
    h.disc("chrome",0,0,.484,.583,.026,12,.007)
    h.disc("forged",0,0,.496,.371,.008,6)
    for i in range(12):
        r=face @ rot(i*30)
        q=Surface(hub,r)
        q.cap(.787,0,.466,.145)
        sector(hub,"beacon",.704,.841,.468,.023,0,4,9,12,r)
hub.finish()

for angle,tag in [(0,"A"),(120,"B"),(-120,"C")]:
    p=Part("Gate_arm_"+tag)
    arm=rot(angle)
    s=Surface(p,arm)
    # Uninterrupted full-width web from inside the hub to inside the drive ring.
    s.box("forged",2.896,0,0,4.932,1.18,.626,.031,.028)
    for j in (-1,1):
        s.box("warning",3.055,j*.515,0,4.116,.15,.73,.028,.032)
        s.box("ink",3.12,j*.569,0,3.241,.042,.234,.011)
    for face in [ID,rot(180,"X")]:
        s=Surface(p,arm @ face)
        s.box("ink",3.11,0,.309,4.202,.958,.078,.014,.056)
        s.box("warning",3.119,0,.357,3.985,.84,.122,.024,.097)
        for y in (-.463,.463):
            s.box("chrome",3.11,y,.348,3.314,.066,.068,.012)
        # Armoured roots, laminated ends, and inset fasteners.
        for x in (1.172,5.02):
            s.box("alloy",x,0,.374,.5,1.172,.108,.016,.088)
            s.box("forged",x,0,.422,.363,.972,.058,.011,.074)
            s.box("ink",x,0,.452,.259,.517,.028,.005,.052)
            s.box("beacon",x,0,.467,.117,.416,.036,.009,.032)
            for j in (-1,1):
                s.cap(x,j*.37,.449,.124)
        for x in (1.59,4.595):
            s.box("stripe",x,0,.417,.134,.81,.019,.003,.022)
        # Solid diagonal warning stripes and two bolted lamp strips.
        for j in range(-3,4):
            s.panel("ink",3.1+j*.361,0,.421,
                    [(-.279,-.376),(-.08,-.376),(.279,.376),(.08,.376)])
        for j in (-1,1):
            s.box("ink",3.102,j*.512,.373,2.826,.142,.049,.009,.036)
            s.box("beacon",3.102,j*.512,.398,2.165,.067,.011,.003,.016)
            for x in (1.81,4.39):
                s.disc("chrome",x,j*.512,.398,.066,.015,6)
    p.finish()
save("rotor",18.8)

"""Rebuild only the intermodal equipment locker. Uses build_models.py's mesh tools."""
from pathlib import Path
from runpy import run_path

lib = run_path(str(Path(__file__).resolve().with_name("build_models.py")))
Part, Vector, ID, rot, save = (lib[n] for n in ("Part", "Vector", "ID", "rot", "save"))
lib["palette"].update({
    "urethane": ("121d26", .03, .77, 0),
    "frame": ("25384a", .53, .42, 0),
    "pressed": ("40576b", .40, .48, 0),
    "enamel": ("536e82", .38, .43, 0),
    "edge": ("7791a3", .58, .37, 0),
    "anodized": ("a5b5bc", .64, .31, 0),
    "safety": ("ee812c", .21, .46, 0),
    "tape": ("eadfc5", .16, .47, 0),
})
lib["reset"]()

class Face:
    """Reference a face by u, v and outward distance from the centre."""
    def __init__(self, part, plane=ID):
        self.p, self.plane = part, plane

    def b(self, m, u, v, z, width, height, d, bevel=0, chamfer=0, axis=ID):
        self.p.box(m, self.plane @ Vector((u,v,z)), (width,height,d),
                   bevel, chamfer, self.plane @ axis, 1)

    def disc(self, m, u, v, z, diameter, d, axis=ID, n=8):
        self.p.disc(m,self.plane @ Vector((u,v,z)),diameter,d,0,self.plane @ axis,n)

    def print(self, m, u, v, z, outline):
        self.p.shape(m,self.plane @ Vector((u,v,z)),outline,.004,0,self.plane)

    def rivet(self, u, v, z, size=.042):
        self.disc("urethane",u,v,z,size,.008)
        self.disc("anodized",u,v,z+.006,size*.7,.009,n=6)

    def code(self, x, y, z, scale):
        # Embossed M4 equipment-class stamp and identification stripes.
        def stamp(dx,shape):
            self.print("tape",x+scale*dx,y,z,[(a*scale,b*scale) for a,b in shape])
        stamp(-.44,[(-.395,-.5),(-.395,.5),(-.18,.5),(0,.15),(.18,.5),
                     (.395,.5),(.395,-.5),(.205,-.5),(.205,.09),(.06,-.199),
                     (-.06,-.199),(-.205,.09),(-.205,-.5)])
        stamp(.46,[(-.35,-.295),(.35,-.295),(.35,-.105),(-.146,-.105),
                   (.1,.5),(-.105,.5),(-.35,-.095)])
        self.b("tape",x+.614*scale,y-.187*scale,z+.003,.19*scale,.634*scale,.005)
        for i in range(3):
            self.b("safety",x+(.93+i*.139)*scale,y,z,.066*scale,.95*scale,.005,
                   axis=rot(-12))

    def plate(self,u,v,z):
        self.b("frame",u,v,z,.58,.32,.027,.004,.025)
        self.b("anodized",u,v,z+.014,.547,.287,.017,.003,.014)
        self.b("urethane",u-.027,v+.089,z+.024,.43,.047,.005)
        for j,width in enumerate((.211,.138,.237)):
            self.b("frame",u-.245+width*.5,v-.043*j+.024,z+.024,width,.016,.004)
        for i,w in enumerate((1,3,1,2,1,3,2,1,1,2,2)):
            self.b("urethane",u+.059+.016*i,v-.042,z+.024,.004*w,.125,.004)
        for i in (-1,1):
            self.disc("frame",u+.25*i,v-.117,z+.024,.022,.004)

    def vent(self,u,v,z,w,h,rows):
        self.b("edge",u,v,z,w,h,.068,.012,.054)
        self.b("urethane",u,v,z+.034,w-.045,h-.045,.034,.005,.039)
        sep=(h-.098)/rows
        for j in range(rows):
            y=v+(j-rows*.5+.5)*sep
            self.b("pressed",u,y,z+.056,w-.155,sep*.59,.045,.004,axis=rot(-27,"X"))
        for side in (-1,1):
            self.b("frame",u+side*w*.252,v,z+.074,.024,h-.072,.039,.004)
            for end in (-1,1):
                self.disc("edge",u+side*(w*.5-.052),v+end*(h*.5-.066),z+.055,.026,.008,n=6)

    def stamp_rib(self,u,v,z,w,h):
        # A folded section. Its tapered flanks catch glancing illumination.
        cross=((-w*.5,.015),(-w*.5,0),(-w*.26,-.082),
               (w*.26,-.082),(w*.5,0),(w*.5,.015))
        self.p.shape("pressed",self.plane @ Vector((u,v,z)),cross,h,.009,
                     self.plane @ rot(-90,"X"),1)

roof = rot(-90,"X")
turns = [rot(90,"Y"),rot(-90,"Y")]

chassis=Part("Welded_chassis")
chassis.box("frame",(0,0,0),(2.897,3.475,2.814),.044,.067,seg=1)
for i in (-1,1):
    for j in (-1,1):
        chassis.box("pressed",(i*1.431,0,j*1.421),(.221,3.34,.22),.021,.032,seg=1)
        chassis.box("frame",(i*1.427,j*1.716,0),(.226,.223,2.786),.02,.032,seg=1)
        chassis.box("frame",(0,i*1.716,j*1.419),(2.791,.224,.22),.019,.031,seg=1)
        for k in (-1,1):
            chassis.box("edge",(i*1.409,j*1.694,k*1.399),(.326,.326,.326),
                        .017,.054,seg=1)
            chassis.box("frame",(i*1.411,j*1.691,k*1.56),(.184,.104,.01),.003,.042,seg=1)
            chassis.box("frame",(i*1.411,j*1.856,k*1.399),(.167,.147,.008),.002,.035,
                        R=rot(-90,"X"),seg=1)
            chassis.box("frame",(i*1.569,j*1.694,k*1.399),(.175,.112,.012),.003,.044,
                        R=rot(90,"Y"),seg=1)
for axis in [ID,*turns,rot(180,"Y")]:
    f=Face(chassis,axis)
    for sign in [-1,1]:
        # Retroreflective edge flashes around the cast corner blocks.
        f.b("safety",sign*1.445,1.361,1.538,.126,.249,.012)
        f.b("tape",sign*1.445,1.171,1.538,.126,.093,.012)
        f.b("safety",sign*1.445,-1.353,1.538,.126,.251,.012)
        for y in (-.943,.169,.928):
            f.rivet(sign*1.44,y,1.539,.053)
        f.b("frame",sign*.756,-1.717,1.53,.481,.184,.037,.01,.026)
        f.b("urethane",sign*.756,-1.717,1.548,.405,.13,.022,.006,.015)
        f.b("edge",sign*.756,-1.779,1.56,.408,.012,.008)
chassis.finish()

panels=Part("Pressed_sides")
for axis in [*turns,rot(180,"Y")]:
    f=Face(panels,axis)
    for j in range(-3,4):
        f.stamp_rib(j*.324,-.5,1.445,.251,2.032)
    f.b("enamel",0,.526,1.483,2.606,.09,.106,.011,.018)
    f.b("edge",0,-1.533,1.485,2.615,.116,.101,.011,.017)
    f.b("pressed",0,1.083,1.456,2.557,1.006,.104,.011,.046)
    f.vent(0,1.259,1.47,1.58,.468,6)
    f.plate(-.427,.794,1.514)
    f.code(.262,.795,1.509,.256)
    for sign in (-1,1):
        f.b("frame",sign*1.188,1.096,1.514,.17,.884,.038,.008,.019)
        for y in (.751,1.434):
            f.rivet(sign*1.188,y,1.538)
        f.b("edge",sign*1.184,-.529,1.491,.113,1.822,.043,.01)
        f.b("pressed",sign*1.184,-.529,1.514,.063,1.598,.025,.005)
panels.finish()

lid=Part("Service_roof")
f=Face(lid,roof)
for i in (-1,1):
    f.b("enamel",i*.43,0,1.739,.824,2.575,.062,.009,.073)
    for j in (-1,1):
        for n in range(3):
            f.b("pressed",i*(.203+n*.209),j*.933,1.778,.154,.505,.053,.009,.043)
        f.rivet(i*.085,j*1.168,1.776)
    f.b("edge",0,i*1.425,1.817,2.452,.104,.036,.006)
    f.b("safety",i*.968,-1.416,1.84,.28,.086,.015)
    f.b("tape",i*.677,-1.416,1.84,.236,.086,.015)
f.vent(-.327,0,1.754,.901,1.104,12)
f.b("frame",.474,0,1.779,.613,1.099,.036,.008,.067)
f.b("pressed",.474,0,1.794,.565,1.056,.023,.007,.057)
f.code(.433,.255,1.807,.244)
f.plate(.474,-.21,1.801)
lid.finish()

web=Part("Tension_bands")
for side in (-1,1):
    u=side*.952
    for axis in [ID,*turns,rot(180,"Y")]:
        f=Face(web,axis)
        f.b("urethane",u,0,1.531,.173,3.366,.028,.005)
        f.b("safety",u,0,1.546,.108,3.366,.014,.003)
        for i in (-1,1):
            f.b("frame",u+i*.039,0,1.553,.007,3.344,.003)
        f.b("edge",u,.757,1.542,.239,.364,.044,.009,.027)
        f.b("frame",u,.757,1.561,.14,.254,.007,.002)
        for j in (-1,1):
            f.b("anodized",u,.757+j*.063,1.562,.164,.038,.006)
        f.b("safety",u,.743,1.562,.051,.137,.006)
        for j in (-1,1):
            f.b("edge",u,j*1.692,1.521,.206,.142,.079,.009,.016)
            f.b("urethane",u,j*1.692,1.559,.119,.053,.009,.002)
    f=Face(web,roof)
    f.b("urethane",u,0,1.792,.173,2.943,.083,.012)
    f.b("safety",u,0,1.832,.108,2.931,.024,.004)
    for i in (-1,1):
        f.b("frame",u+i*.039,0,1.845,.007,2.882,.003)
        f.b("edge",u,i*1.278,1.832,.198,.147,.056,.008,.018)
        f.b("urethane",u,i*1.278,1.856,.123,.039,.008)
        f.b("safety",u,i*1.492,1.771,.108,.191,.021,.003,axis=rot(-47*i,"X"))
        f.b("edge",i*1.437,u,1.825,.164,.206,.047,.009,.018)
        f.b("urethane",i*1.437,u,1.848,.045,.117,.009)
web.finish()

for i,tag in [(-1,"L"),(1,"R")]:
    door=Part("Equipment_hatch_"+tag,(i*1.283,0,1.485))
    f=Face(door)
    f.b("pressed",i*.657,0,1.426,1.287,3.166,.116,.014,.052)
    f.b("frame",i*.552,0,1.484,.638,2.834,.036,.007,.041)
    f.vent(i*.556,1.03,1.471,.561,.653,8)
    for j in range(3):
        f.stamp_rib(i*(.356+j*.194),-.62,1.456,.157,1.381)
    f.b("enamel",i*.553,.36,1.495,.565,.556,.026,.005,.021)
    if i==1:
        f.code(.521,.395,1.51,.249)
    else:
        f.plate(-.55,.35,1.507)
    f.disc("edge",i*.13,0,1.513,.068,3.029,rot(90,"X"),10)
    for j in (-1,1):
        for y in (.68,1.404):
            f.b("anodized",i*.131,j*y,1.509,.178,.114,.101,.01,.012)
            f.b("frame",i*1.255,j*y,1.488,.241,.148,.105,.011,.022)
            f.disc("anodized",i*1.314,j*y,1.511,.077,.213,rot(90,"X"))
    f.b("urethane",i*.335,-.162,1.524,.524,.154,.046,.009,.028)
    f.b("anodized",i*.349,-.156,1.55,.484,.058,.022,.007)
    f.b("safety",i*.466,-.156,1.556,.219,.078,.015,.004)
    f.b("frame",i*.313,-.16,1.555,.052,.133,.019,.003)
    door.finish()
save("locker",7.38)

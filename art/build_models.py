"""Original models for 失重快递. Run in Blender 5.2.5 LTS:
blender --background --factory-startup --python build_models.py

All design dimensions are in metres using the game axes (X right/Y up/Z front).
The Blender files use Z up and -Y front. Each object groups the solids of one
functional part. Separate rail mounts and moving carriage origins are retained.
"""
from pathlib import Path
from math import pi, cos, sin, radians
from functools import lru_cache
import bpy, bmesh
from mathutils import Matrix, Vector

ART = Path(__file__).resolve().parent
MODELS = ART.parent / 'game' / 'models'
MODELS.mkdir(exist_ok=True, parents=True)
AXES = Matrix(((1,0,0),(0,0,-1),(0,1,0)))
ID = Matrix.Identity(3)
def rot(angle, axis='Z'):
    return Matrix.Rotation(radians(angle), 3, axis)

def linear(s):
    rgb = [int(s[i:i+2],16)/255 for i in (0,2,4)]
    return tuple(v / 12.92 if v<=0.04045 else ((v+0.055)/1.055)**2.4 for v in rgb) + (1.,)

palette = {
    'ink': ('122132', .32,.42,0),
    'rubber': ('19202a', .05,.71,0),
    'slate': ('33485c', .42,.41,0),
    'alloy': ('869daf', .59,.32,0),
    'ivory': ('faf3e2', .10,.32,0),
    'pearl': ('cddae0', .18,.36,0),
    'orange': ('ff851e', .09,.32,0),
    'gold': ('ffb635', .12,.35,0),
    'rust': ('b14318', .14,.43,0),
    'mint': ('56ffdc', .08,.26,2.15),
    'teal': ('1dad9e', .24,.36,.16),
    'amber': ('ff992a', .06,.22,1.65),
}

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    scene.unit_settings.system = 'METRIC'
    scene.unit_settings.scale_length = 1.0
    scene.view_settings.view_transform = 'Standard'
    for key, (hexvalue, metallic, roughness, glow) in palette.items():
        mat = bpy.data.materials.new('Parcel_' + key)
        mat.diffuse_color = color = linear(hexvalue)
        mat.use_nodes = True
        mat.use_backface_culling = True
        bsdf = mat.node_tree.nodes.get('Principled BSDF')
        bsdf.inputs['Base Color'].default_value = color
        bsdf.inputs['Metallic'].default_value = metallic
        bsdf.inputs['Roughness'].default_value = roughness
        if glow:
            bsdf.inputs['Emission Color'].default_value = color
            bsdf.inputs['Emission Strength'].default_value = glow

def outline(w,h,c):
    a,b = w*.5,h*.5
    if not c:
        return ((-a,-b),(a,-b),(a,b),(-a,b))
    return ((-a+c,-b),(a-c,-b),(a,-b+c),(a,b-c),(a-c,b),(-a+c,b),(-a,b-c),(-a,-b+c))

@lru_cache(None)
def solid(profile, depth, bevel, sections):
    """Extrude any planar profile, keeping hard-surface bevels as actual loops."""
    loops = len(profile)
    p = [(x,y,z) for z in (-depth*.5,depth*.5) for x,y in profile]
    f = [tuple(reversed(range(loops))),tuple(range(loops,2*loops))]
    for i in range(loops):
        j = (i+1)%loops
        f.append((i,j,j+loops,i+loops))
    bm = bmesh.new()
    verts = [bm.verts.new(x) for x in p]
    for face in f:
        bm.faces.new(tuple(verts[i] for i in face))
    bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
    if bevel>0:
        bmesh.ops.bevel(bm,geom=list(bm.edges),offset=bevel,segments=sections,
                        affect='EDGES',profile=.5,clamp_overlap=True)
    bm.verts.index_update()
    points = tuple(v.co.copy() for v in bm.verts)
    faces = tuple(tuple(v.index for v in face.verts) for face in bm.faces)
    bm.free()
    return points,faces

class Part:
    def __init__(self, name, pivot=(0,0,0)):
        self.name = name
        self.pivot = Vector(pivot)
        self.points = []
        self.faces = []
        self.index = []
        self.mats = []

    def add(self, points, faces, material, p, basis):
        if material not in self.mats:
            self.mats.append(material)
        mi = self.mats.index(material)
        offset = len(self.points)
        origin = AXES @ (Vector(p)-self.pivot)
        transform = AXES @ basis
        self.points.extend(origin + transform @ v for v in points)
        self.faces.extend(tuple(offset+i for i in f) for f in faces)
        self.index.extend([mi]*len(faces))

    def shape(self, m, p, profile, d, b=0, R=ID, seg=2):
        v, f = solid(tuple(profile), d, b, seg)
        self.add(v, f, m, p, R)

    def box(self, m, p, size, b=0, c=0, R=ID, seg=2):
        w,h,d = size
        self.shape(m,p,outline(w,h,c),d,b,R,seg)

    def disc(self, m, p, dia, d, b=0, R=ID, n=12):
        self.shape(m,p,[(dia*.5*cos(i*2*pi/n),dia*.5*sin(i*2*pi/n)) for i in range(n)],d,b,R,1)

    def finish(self):
        mesh = bpy.data.meshes.new(self.name + '_geometry')
        mesh.from_pydata(self.points,[],self.faces)
        for mat in self.mats:
            mesh.materials.append(bpy.data.materials['Parcel_' + mat])
        mesh.polygons.foreach_set('material_index',self.index)
        mesh.polygons.foreach_set('use_smooth',[True]*len(self.faces))
        mesh.update()
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.location = AXES @ self.pivot
        normal = obj.modifiers.new('Machined normals','WEIGHTED_NORMAL')
        normal.keep_sharp = True
        normal.weight = 78
        return obj

def save(name, distance):
    bpy.context.view_layer.update()
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == 'VIEW_3D':
                space = area.spaces.active
                space.region_3d.view_distance = distance
                space.region_3d.view_rotation = Vector((.52,-1,.38)).to_track_quat('Z','Y')
                space.region_3d.view_perspective = 'ORTHO'
                space.shading.color_type = 'MATERIAL'
                space.shading.show_cavity = True
                space.overlay.show_floor = False
                space.overlay.show_axis_x = False
                space.overlay.show_axis_y = False
    bpy.ops.wm.save_as_mainfile(filepath=str(ART/(name+'.blend')),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(MODELS/(name+'.glb')), export_format='GLB',
                              export_yup=True,export_apply=True,export_animations=False,
                              export_extras=True,export_texcoords=False,export_normals=True,
                              export_cameras=False,export_lights=False)

def bolt(part, x, y, z, dia=.023):
    part.disc('ink',(x,y,z),dia,.006,n=8)
    part.disc('alloy',(x,y,z+.003),dia*.62,.004,n=6)

def chevron(part, p, sz, material, R=ID, depth=.003):
    part.shape(material,p,[(a*sz,b*sz) for a,b in [(-.5,-.25),(0,.04),(.5,-.25),(.5,-.035),(0,.26),(-.5,-.035)]],depth,R=R)

def fragile(part,x,y,z,s,m):
    # Two halves of a stemmed glass, with a clear lightning-shaped fracture.
    def ink(points):
        part.shape(m,(x,y,z),[(a*s,b*s) for a,b in points],.003)
    ink([(-.365,.46),(.035,.46),(-.12,.17),(.038,.17),(-.09,-.06),
         (-.176,-.04),(-.29,.055),(-.338,.16)])
    ink([(.125,.46),(.365,.46),(.338,.16),(.29,.055),(.176,-.04),
         (.04,-.085),(.04,-.355),(.245,-.395),(.245,-.46),(-.245,-.46),
         (-.245,-.395),(-.04,-.355),(-.04,-.09),(.168,.235),(.016,.235)])

def crate():
    reset()
    p = Part('Impact_shell')
    p.box('rust',(0,0,0),(1.16,.816,.764),.048,.075,seg=3)
    p.box('orange',(0,-.092,0),(1.182,.632,.785),.032,.053,seg=3)
    p.box('ink',(0,.22,0),(1.172,.057,.774),.018)
    p.box('gold',(0,.328,0),(1.186,.183,.79),.034,.04,seg=3)
    p.box('rust',(0,-.406,0),(1.068,.045,.685),.017)
    p.finish()
    p = Part('Corner_protectors')
    for i in (-1,1):
        for j in (-1,1):
            for k in (-1,1):
                p.box('rubber',(i*.516,j*.374,k*.314),(.213,.182,.223),.033,.035)
                p.box('ivory',(i*.531,j*.384,k*.326),(.188,.172,.208),.018,.037)
                p.box('pearl',(i*.536,j*.393,k*.402),(.13,.086,.058),.013,.012)
                if k==1:
                    bolt(p,i*.537,j*.389,.431,.034)
            p.box('slate',(i*.583,j*.386,0),(.056,.119,.47),.015)
            p.box('ivory',(i*.609,j*.388,0),(.023,.074,.449),.009)
        for k in (-1,1):
            p.box('rubber',(i*.572,0,k*.365),(.079,.653,.085),.014)
            p.box('slate',(i*.574,0,k*.39),(.057,.622,.036),.009)
            for y in (-.192,-.15,-.108):
                p.box('gold',(i*.575,y,k*.409),(.044,.014,.003),R=rot(-22*i))
            p.box('ink',(i*.339,0,k*.395),(.088,.866,.032),.01)
            p.box('slate',(i*.339,0,k*.412),(.053,.862,.009),.003)
        p.box('ink',(i*.339,.417,0),(.088,.04,.82),.01)
        p.box('slate',(i*.339,.438,0),(.052,.009,.793),.003)
        p.box('ink',(i*.339,-.416,0),(.088,.036,.82),.01)
    p.finish()
    for i,tag in [(-1,'L'),(1,'R')]:
        p = Part('Lid_latch_'+tag,(i*.339,.287,.416))
        p.box('ink',(i*.339,.212,.406),(.14,.216,.032),.01,.024)
        p.box('alloy',(i*.339,.221,.417),(.112,.16,.026),.006,.015)
        p.box('ivory',(i*.339,.207,.428),(.086,.119,.014),.005,.009)
        p.box('slate',(i*.339,.225,.436),(.06,.028,.006),.002)
        p.box('mint',(i*.339,.225,.44),(.037,.012,.002))
        p.disc('ink',(i*.339,.286,.42),.032,.118,.002,rot(90,'Y'))
        p.finish()
    p = Part('Recessed_handles')
    p.box('rust',(0,.413,-.04),(.489,.039,.201),.016)
    p.box('ink',(0,.431,-.04),(.466,.02,.178),.008)
    for i in (-1,1):
        p.box('alloy',(i*.184,.44,-.04),(.053,.043,.127),.008)
        p.box('ink',(i*.584,-.012,.012),(.032,.315,.483),.016)
        p.box('slate',(i*.6,-.01,.012),(.018,.226,.42),.009)
        p.box('ink',(i*.61,-.015,.012),(.013,.167,.35),.005)
        p.box('ivory',(i*.612,.028,.012),(.027,.045,.339),.009)
        for j in range(5):
            p.box('rust',(i*.592,.291,(j-2)*.076),(.006,.056,.039),.002)
    p.disc('rubber',(0,.448,-.04),.045,.341,.003,rot(90,'Y'),16)
    for i in range(-5,6):
        p.disc('slate',(i*.026,.448,-.04),.047,.007,0,rot(90,'Y'))
    p.finish()
    p = Part('Freight_markings')
    p.box('rust',(0,-.066,.393),(.551,.442,.012),.004,.031)
    p.box('gold',(0,-.066,.399),(.53,.427,.008),.003,.027)
    p.box('ink',(-.093,-.048,.404),(.306,.345,.007),.002,.024)
    fragile(p,-.093,-.05,.409,.283,'ivory')
    for i in range(2):
        chevron(p,(.156,.034+i*.056,.408),.145,'ink')
    # Stencilled consignment number.
    p.box('ink',(.115,-.102,.406),(.086,.135,.005),.001,.014)
    p.box('gold',(.115,-.102,.41),(.028,.083,.004),.001,.004)
    p.shape('ink',(.208,-.102,.407),[(-.039,.047),(-.011,.0675),(.018,.0675),(.018,-.0675),(-.013,-.0675),(-.013,.028),(-.039,.02)],.006)
    p.box('ivory',(.152,-.22,.407),(.163,.058,.005))
    x = .078
    for width in (4,1,5,2,1,6,4,2,4,1,2,6,2,3,2):
        p.box('ink',(x,-.22,.411),(width*.002,.042,.003))
        x += width*.002+.004
    p.box('ink',(0,.316,.395),(.515,.095,.018),.006,.014)
    p.box('mint',(-.066,.316,.406),(.302,.025,.006),.002)
    for i in range(3):
        p.box('ivory',(.14+i*.034,.316,.406),(.019,.036,.006),.002,R=rot(-22))
    for i in (-1,1):
        p.box('rust',(i*.47,-.044,.39),(.119,.419,.009),.003,.011)
        p.box('gold',(i*.47,-.044,.395),(.096,.392,.007),.002,.008)
        for j in range(4):
            p.box('ink',(i*.47,-.196+j*.048,.4),(.067,.022,.004),.001,R=rot(i*-25))
        for j in range(2):
            chevron(p,(i*.47,.054+j*.046,.4),.079,'ink')
        p.box('ink',(i*.474,.416,0),(.131,.023,.393),.007)
        for j in range(3):
            chevron(p,(i*.474,.429,-.07+j*.064),.098,'gold',rot(-90,'X'))
    p.box('ink',(0,.416,.219),(.484,.022,.164),.009)
    for i in range(-2,3):
        p.box('mint' if i<1 else 'slate',(i*.077,.429,.219),(.061,.006,.077),.002,R=rot(19,'Y'))
    p.box('slate',(0,-.065,-.394),(.5,.42,.019),.009,.045)
    for i in (-1,0,1):
        chevron(p,(0,-.101+i*.095,-.406),.194,'gold',rot(180,'Y'))
    p.finish()
    save('crate',2.65)

def dock():
    reset()
    p = Part('Receiver_backplate')
    p.box('rubber',(0,0,-.786),(3.28,2.68,.231),.048,.348)
    p.box('slate',(0,0,-.705),(3.226,2.611,.196),.033,.314)
    p.box('ink',(0,0,-.625),(2.944,2.381,.121),.023,.288)
    p.box('teal',(0,0,-.592),(2.55,2.121,.089),.017,.25)
    p.box('ink',(0,0,-.567),(2.491,2.063,.106),.021,.248)
    # Rubber contact pads and recess stay behind the load.
    p.box('rubber',(0,0,-.532),(1.72,1.285,.07),.012,.131)
    p.finish()
    p = Part('Cradle')
    for i in (-1,1):
        p.box('slate',(0,i*.709,-.252),(1.941,.355,.655),.029,.083)
        p.box('alloy',(0,i*.701,.041),(1.876,.288,.122),.016,.051)
        p.box('ink',(0,i*.701,.108),(1.56,.197,.041),.01,.033)
        for j in (-1,1):
            p.box('rubber',(j*.446,i*.574,-.101),(.253,.156,.768),.019,.033)
            p.box('pearl',(j*.446,i*.625,.226),(.278,.248,.207),.015,.034)
            p.box('ink',(j*.446,i*.62,.335),(.201,.135,.035),.012,.016)
            p.box('mint',(j*.446,i*.62,.354),(.149,.039,.006),.002)
            p.box('alloy',(j*.846,i*.337,-.261),(.202,.248,.489),.02,.049)
        for j in (-1,0,1):
            chevron(p,(j*.157,i*.708,.133),.129,'mint',rot(180 if i==1 else 0),.009)
    p.finish()
    p = Part('Locator')
    # Transverse carriage guides stay behind the clamp.
    for i in (-1,1):
        p.box('ink',(i*1.129,0,-.206),(.796,.914,.453),.025,.094)
        for j in (-1,1):
            p.disc('alloy',(i*1.146,j*.27,.067),.075,.891,.006,rot(90,'Y'),16)
            p.box('slate',(i*1.129,j*.36,.05),(.81,.065,.126),.009)
        p.box('rust',(i*1.132,0,.04),(.764,.157,.105),.01)
        for step in range(9):
            p.box('gold',(i*(.81+step*.078),0,.095),(.031,.13,.014),.003,R=rot(-24*i))
    p.finish()
    p = Part('Armoured_fascia')
    for i in (-1,1):
        for j in (-1,1):
            # Chamfered corner armour with amber registration marks.
            cap = [(x*i,y*j) for x,y in [(1.01,.492),(1.604,.492),(1.604,.963),(1.282,1.285),(.95,1.285),(.95,.901),(1.01,.846)]]
            p.shape('ivory',(0,0,-.251),cap,.588,.026)
            p.box('slate',(i*1.285,j*.696,.044),(.428,.24,.029),.009,.041)
            for n in range(4):
                p.box('gold',(i*(1.16+n*.085),j*.696,.063),(.042,.149,.011),.002,R=rot(-23*i*j))
            for x,y in [(1.079,1.126),(1.485,.91)]:
                bolt(p,i*x,j*y,.046,.071)
            p.box('slate',(i*1.289,j*.978,.052),(.326,.12,.039),.009,.026,rot(-45*i*j))
            p.box('mint',(i*1.289,j*.978,.074),(.244,.055,.012),.004,.013,rot(-45*i*j))
        p.box('pearl',(0,i*1.105,-.211),(1.849,.415,.602),.017,.064)
        p.box('slate',(0,i*1.108,.089),(1.563,.281,.083),.013,.048)
        p.box('ink',(0,i*1.108,.139),(1.439,.213,.044),.013,.031)
        p.box('mint',(0,i*1.108,.167),(.43,.04,.015),.004)
        for j in (-1,1):
            for n in range(6):
                h = .113 if n%3==0 else .057
                p.box('pearl',(j*(.287+n*.072),i*1.108,.164),(.017,h,.008),.002)
            bolt(p,j*.828,i*1.114,.094,.047)
        p.box('slate',(i*1.503,0,-.055),(.293,.934,.93),.027,.054)
        p.box('ivory',(i*1.517,0,.346),(.266,.856,.258),.024,.053)
        p.box('ink',(i*1.517,0,.477),(.143,.667,.04),.012,.035)
        p.box('mint',(i*1.517,0,.502),(.049,.492,.016),.005)
    p.finish()
    p = Part('Registration_print')
    for i in (-1,1):
        for j in (-1,1):
            p.box('mint',(i*.493,j*.45,-.494),(.266,.039,.022),.004)
            p.box('mint',(i*.604,j*.349,-.494),(.044,.216,.022),.004)
        p.box('teal',(i*.421,0,-.49),(.067,.28,.034),.009)
    p.box('slate',(0,0,-.498),(.604,.714,.067),.022,.081)
    fragile(p,0,0,-.463,.564,'mint')
    p.finish()
    for i, tag in [(-1,'L'),(1,'R')]:
        # The open jaw slides 320 mm toward the centre. The front lip sits
        # beyond the case face and covers its side trim once secured.
        q = Part('Clamp_'+tag,(i*1.075,0,0))
        q.box('slate',(i*1.136,0,.278),(.375,.893,.365),.026,.062)
        q.box('rubber',(i*1.001,0,.204),(.111,.512,.676),.016,.025)
        q.box('orange',(i*1.099,0,.526),(.468,.841,.164),.025,.077)
        q.box('ink',(i*.946,0,.473),(.241,.609,.064),.012,.059)
        q.box('gold',(i*.961,0,.551),(.268,.599,.142),.019,.057)
        q.box('ink',(i*1.095,0,.608),(.368,.409,.074),.015,.055)
        for n in range(2):
            chevron(q,(i*(1.037+.109*n),0,.65),.213,'gold',rot(90*i),.012)
        for j in (-1,1):
            bolt(q,i*1.196,j*.308,.612,.067)
            q.box('ivory',(i*1.056,j*.305,.615),(.137,.036,.013),.003)
            q.disc('ink',(i*1.211,j*.268,.274),.112,.199,.007,rot(90,'Y'))
        obj = q.finish()
        obj['closing_delta_x'] = -i*.32
    save('dock',5.4)

def rail():
    reset()
    for s,tag in [(-1,'L'),(1,'R')]:
        p = Part('Shoe_'+tag,(s*.765,0,-.28))
        p.box('ink',(s*.765,0,-.248),(.27,.353,.064),.011,.054,seg=1)
        p.box('ivory',(s*.765,0,-.208),(.232,.315,.076),.01,.049,seg=1)
        p.disc('slate',(s*.765,0,-.147),.194,.091,.008)
        p.disc('gold',(s*.765,0,-.092),.141,.043,.004)
        for j in (-1,1):
            p.disc('ink',(s*.765,j*.124,-.168),.029,.009,n=6)
        p.finish()
    p = Part('Grip')
    # Continuous U-shaped tube with two radiused returns.
    section = 12
    path = [(-.765,-.15,pi*.5)]
    for i in range(6):
        a = (5-i)*pi/10
        path.append((-.675-.09*sin(a),-.09+.09*cos(a),a))
    for i in range(6):
        a = -i*pi/10
        path.append((.675-.09*sin(a),-.09+.09*cos(a),a))
    path.append((.765,-.15,-pi*.5))
    points, faces = [], []
    for i,(x,z,t) in enumerate(path):
        for j in range(section):
            a = j*2*pi/section
            points.append(Vector((x-.057*sin(t)*sin(a),.057*cos(a),z+.057*cos(t)*sin(a))))
            if i:
                k = (i-1)*section+j
                l = (i-1)*section+(j+1)%section
                faces.append((k,l,l+section,k+section))
    p.add(points,faces,'mint',(0,0,0),ID)
    for i in (-1,1):
        p.disc('ink',(i*.582,0,0),.132,.14,.006,rot(90,'Y'))
        p.disc('ivory',(i*.574,0,0),.14,.073,.005,rot(90,'Y'))
        for j in range(3):
            p.disc('teal',(i*(.309+j*.067),0,0),.119,.014,0,rot(90,'Y'))
    p.finish()
    save('rail',2.9)

if __name__ == '__main__':
    crate()
    dock()
    rail()

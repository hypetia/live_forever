class_name ActorVisual
extends RefCounted
## A small shared texture mesh follows the existing action joints. No simulation state is touched.
const COLUMNS := 3
const ROWS := 15 * 4 - 1
const MAX_MESHES := 96
static var bindings: Dictionary = {}
static var meshes: Dictionary = {}

static func scale_for(id: String) -> Vector2:
 return Vector2(.78,.76) if id=='conan' else Vector2(1.1,.84) if id=='pooh' else Vector2(.95,.82) if id=='mickey' else Vector2.ONE

static func height(id: String) -> float:
 return 101.0*scale_for(id).y

static func remap(data: Dictionary) -> Dictionary:
 var result:=data.duplicate()
 for key in ['hip','shoulder','head','knee_l','knee_r','left','right']:
  var point:Vector2=data[key]
  var vertical:float={'hip':1.65,'shoulder':1.35,'head':1.32,'knee_l':1.5,'knee_r':1.5,'left':1.0,'right':1.0}[key]
  result[key]=Vector2(point.x*.85,point.y*vertical)
 # Hands that touch a real work surface retain that exact surface height.
 var contact:bool=data.get('world_contact',false) or data.get('stationary',false) or data['mode'] in ['craft','repair','build','door','window','search','cook','aid']
 for key in ['front','back']:
  var point:Vector2=data[key];result[key]=Vector2(point.x,point.y*(1.0 if contact else 1.32))
 if data['mode']=='sleep':result['root']=data['root']+Vector2(0,-14)
 return result

# Each row contains atlas coordinates for the rigid head, chest, sleeve,
# elbow, wrist, fingers, trouser thigh, knee, ankle, boot and jacket hem.
# Segments are authored independently, so a crossing leg never folds the coat.
const CUTS := {
 "lin":[[242,9,79,69],[288,71,96,198],[232,92,34],[208,149,34],[213,197,25],[218,227,25],[257,260,44],[244,295,39],[234,339,32],[286,330,72,31],270],
 "xu":[[554,5,74,67],[592,65,86,188],[542,88,28],[523,148,24],[524,201,23],[531,230,22],[564,224,30],[545,290,30],[538,339,26],[594,330,68,33],282],
 "chen":[[839,5,77,70],[875,68,90,181],[828,94,32],[806,147,31],[807,202,27],[815,232,25],[855,200,42],[838,266,39],[825,328,32],[875,320,74,40],197],
 "he":[[1121,7,80,70],[1171,70,78,182],[1123,96,32],[1106,145,30],[1106,197,23],[1110,232,23],[1145,261,34],[1130,300,34],[1121,338,28],[1175,329,70,32],270],
 "gu":[[235,369,83,67],[286,430,78,547],[241,450,27],[231,500,24],[226,555,18],[226,584,19],[260,572,39],[251,623,31],[234,675,26],[281,659,72,65],599],
 "tang":[[555,364,68,61],[591,420,87,554],[537,445,27],[522,502,27],[522,560,23],[530,587,23],[563,569,32],[549,626,32],[532,682,26],[599,687,71,37],579],
 "alice":[[825,368,88,65],[878,430,69,545],[837,449,20],[819,501,17],[809,560,18],[811,585,18],[850,582,34],[842,628,34],[824,681,27],[879,672,66,52],584],
 "rick":[[1120,364,102,71],[1173,425,87,544],[1119,449,29],[1102,501,27],[1106,554,21],[1110,588,23],[1159,559,39],[1142,625,34],[1121,685,29],[1189,684,66,38],548],
 "tesla":[[247,726,75,61],[285,785,74,894],[233,806,28],[222,860,25],[224,912,20],[230,949,21],[269,904,35],[247,978,34],[233,1049,29],[293,1045,69,35],903],
 "walker":[[568,725,76,65],[587,780,80,903],[542,797,25],[527,860,23],[528,906,21],[535,944,20],[567,919,36],[550,982,31],[533,1040,26],[584,1036,74,36],922],
 "runner":[[851,725,69,65],[871,780,70,895],[825,801,24],[815,852,22],[812,901,18],[816,943,19],[855,902,33],[837,969,31],[817,1040,24],[869,1033,67,39],900],
 "brute":[[1151,726,66,61],[1173,777,95,917],[1119,798,36],[1100,862,34],[1097,906,32],[1108,945,32],[1156,924,46],[1134,986,43],[1122,1040,34],[1181,1035,78,44],937],
 "conan":[[106,20,142,106],[176,123,86,290],[128,146,24],[106,214,22],[100,265,14],[101,288,17],[155,294,24],[151,346,20],[148,397,18],[192,394,55,36],317],
 "pooh":[[98,35,165,157],[180,190,142,320],[119,209,29],[102,253,29],[102,275,26],[102,294,24],[149,343,39],[147,377,41],[146,410,40],[181,403,81,29],366],
 "mickey":[[89,26,185,178],[180,186,117,282],[126,204,21],[103,248,20],[101,273,16],[104,297,24],[149,312,20],[145,352,18],[142,385,18],[181,383,96,45],310]
}

# Corners in clockwise order around a tapered bone, with overlapping caps.
static func _strip(a: Vector2,b: Vector2,wa: float,wb: float,cap: float=0.0) -> Array:
 var axis:=(b-a).normalized()
 if axis.is_zero_approx():axis=Vector2.DOWN
 var side:=axis.orthogonal()*.5
 a-=axis*cap;b+=axis*cap
 return [a-side*wa,a+side*wa,b+side*wb,b-side*wb]

static func _box(rect: Array) -> Array:
 var p:=Vector2(rect[0],rect[1]);var w:=Vector2(rect[2],0);var h:=Vector2(0,rect[3])
 return [p,p+w,p+w+h,p+h]

static func _sample(a: Array,b: Array) -> Array:
 return _strip(Vector2(a[0],a[1]),Vector2(b[0],b[1]),a[2],b[2])

static func _binding(id: String) -> Dictionary:
 if bindings.has(id):return bindings[id]
 var cut:Array=CUTS[id]
 var chest:Array=cut[1]
 var centre:=float(chest[0]);var span:=float(chest[2])
 var upper:=_sample(cut[2],cut[3]);var lower:=_sample(cut[3],cut[4]);var hand:=_sample(cut[4],cut[5])
 var thigh:=_sample(cut[6],cut[7]);var calf:=_sample(cut[7],cut[8]);var boot:=_box(cut[9])
 var torso:=_strip(Vector2(centre,chest[1]),Vector2(centre,chest[3]),span*.9,span)
 var hem:=_strip(Vector2(centre,chest[3]-4),Vector2(centre,cut[10]),span,span*.92)
 var surfaces:=[upper,lower,hand,thigh,calf,boot,thigh,calf,boot,torso,hem,_box(cut[0]),upper,lower,hand]
 var uvs:=PackedVector2Array();var indices:=PackedInt32Array();var colors:=PackedColorArray()
 var size:=RealismAssets.figure_texture(id).get_size()
 for part in range(surfaces.size()):
  var quad:Array=surfaces[part]
  for y in range(4):
   for x in range(4):
    var light:float=[.73,1.0,1.04,.88][x] if part!=11 else 1.0
    if part<6:light*=.72
    colors.append(Color(light,light,light))
    uvs.append(quad[0].lerp(quad[3],y/3.0).lerp(quad[1].lerp(quad[2],y/3.0),x/3.0)/size)
    if x<3 and y<3:
     var i:=part*16+y*4+x
     indices.append_array(PackedInt32Array([i,i+4,i+1,i+1,i+4,i+5]))
 var result:={'uvs':uvs,'indices':indices,'colors':colors}
 bindings[id]=result
 return result

# Two-link joint with a pole direction. Work contacts and planted feet stay
# fixed even during recoil. Near full extension the chain straightens.
static func hinge(origin: Vector2,tip: Vector2,length: float,pole: float) -> Vector2:
 var half:=(tip-origin)*.5
 var bend:=sqrt(maxf(0,length*length-half.length_squared()))
 return origin+half+half.normalized().orthogonal()*pole*minf(bend,length*.74)

static func _target_joints(data: Dictionary) -> Dictionary:
 var f:float=data['facing'];var shoulder:Vector2=data['shoulder'];var hip:Vector2=data['hip']
 var left:Vector2=data['back'];var right:Vector2=data['front']
 var arm_l:=shoulder+Vector2(6*f,2);var arm_r:=shoulder+Vector2(-6*f,2)
 var knee_l:Vector2=data['knee_l'];var knee_r:Vector2=data['knee_r']
 if data['mode'] in ['walk','run','sneak','search','vault','backstep']:
  knee_l=hinge(hip+Vector2(-3*f,0),data['left'],19,f)
  knee_r=hinge(hip+Vector2(3*f,0),data['right'],19,f)
 return {'hip':hip,'shoulder':shoulder,'neck':shoulder+Vector2(0,-8),'crown':data['head']+Vector2(0,-11),
  'arm_l':arm_l,'elbow_l':hinge(arm_l,left,16,-f),'hand_l':left,
  'arm_r':arm_r,'elbow_r':hinge(arm_r,right,16,-f),'hand_r':right,
  'knee_l':knee_l,'foot_l':data['left'],'knee_r':knee_r,'foot_r':data['right']}

static func _arm(joints: Dictionary,side: String,width: float) -> Array:
 var a:Vector2=joints['arm_'+side];var elbow:Vector2=joints['elbow_'+side];var grip:Vector2=joints['hand_'+side]
 var wrist:=grip.move_toward(elbow,minf(5,grip.distance_to(elbow)*.45))
 return [_strip(a,elbow,width,width*.82,2),_strip(elbow,wrist,width*.87,width*.6,1.7),_strip(wrist,grip,width*.6,width*.57,1.6)]

static func _leg(joints: Dictionary,side: String,width: float,f: float) -> Array:
 var a:Vector2=joints['hip']+Vector2((-4 if side=='l' else 4)*f,0)
 var knee:Vector2=joints['knee_'+side];var foot:Vector2=joints['foot_'+side]
 var ankle:=foot+Vector2(0,-3.2)
 var shoe:=_box([foot.x-5*f,foot.y-6,16*f,9])
 return [_strip(a,knee,width,width*.82,2.5),_strip(knee,ankle,width*.87,width*.59,2),shoe]

static func deformed_vertices(id: String,data: Dictionary) -> PackedVector3Array:
 var joints:=_target_joints(data)
 var f:float=data['facing']
 var toy:=id in ['pooh','mickey']
 var bulk:=1.25 if id=='brute' else 1.14 if id in ['lin','pooh'] else .9 if id in ['alice','gu','runner'] else 1.0
 var chest:Vector2=joints['shoulder'];var hip:Vector2=joints['hip']
 var head:Vector2=data['head']
 var up:=(chest-hip).normalized()
 var neck:=chest+up*5.5
 var crown:=head+Vector2(0,-11)
 var head_h:=32.0 if toy else 26.0 if id=='conan' else 19.0
 var scalp:Array=CUTS[id][0]
 # Preserve a neck overlap even while recoil separates the animated anchors.
 crown.y=maxf(crown.y,neck.y-head_h+3.5)
 crown.x=clampf(crown.x,neck.x-5,neck.x+5)
 var head_w:=head_h*float(scalp[2])/float(scalp[3])
 var face:=_box([crown.x-head_w*f*.5,crown.y,head_w*f,head_h])
 var hem:=clampf((float(CUTS[id][10])-float(CUTS[id][1][3]))*.25,2,20)
 var pieces:=_arm(joints,"l",9*bulk)
 pieces.append_array(_leg(joints,"l",12*bulk,f))
 pieces.append_array(_leg(joints,"r",12*bulk,f))
 pieces.append(_strip(neck,hip,23*bulk,21*bulk,2.2))
 pieces.append(_strip(hip+up,hip+Vector2(-up.x*hem*.5,hem),22*bulk,24*bulk,1))
 pieces.append(face)
 pieces.append_array(_arm(joints,"r",9*bulk))
 var points:=PackedVector3Array()
 points.resize(pieces.size()*16)
 for part in range(pieces.size()):
  var quad:Array=pieces[part]
  for row in range(4):
   var a:Vector2=quad[0].lerp(quad[3],row/3.0)
   var b:Vector2=quad[1].lerp(quad[2],row/3.0)
   # Project a rounded shoulder and cuff. Faces and soles remain rigid.
   if part not in [5,8,11]:
    var taper:=.33 if row==0 and part not in [9,10] else .12 if row==3 else 0.0
    var delta:=(b-a)*taper*.5
    a+=delta;b-=delta
   for col in range(4):
    var u:=col/3.0
    if f<0 and part not in [5,8,11]:u=1.0-u
    var p:=a.lerp(b,u)
    points[part*16+row*4+col]=Vector3(p.x,p.y,0)
 return points

static func draw(c: CanvasItem,id: String,data: Dictionary,tint: Color=Color.WHITE,slot: String="") -> void:
 var key:=str(c.get_instance_id())+':'+id+':'+slot
 var rate:=15.0 if data['mode'] in ['idle','cold','sleep'] else 30.0
 # Contact points and measured motion may change before the clock does.
 var stamp:=hash([data['mode'],data['facing'],floori(float(data['time'])*rate),floori(float(data.get('progress',0))*30),data['front'].round(),data['left'].round(),data['right'].round()])
 if not meshes.has(key):
  if meshes.size()>=MAX_MESHES:meshes.erase(meshes.keys()[0])
  meshes[key]={'mesh':ArrayMesh.new(),'stamp':-1}
 var entry:Dictionary=meshes[key];var mesh:ArrayMesh=entry['mesh']
 # Local bone animation is 30 fps (idle breathing 15); world movement and input remain 60 fps.
 if entry['stamp']!=stamp:
  var binding:=_binding(id)
  var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
  arrays[Mesh.ARRAY_COLOR]=binding["colors"]
  arrays[Mesh.ARRAY_VERTEX]=deformed_vertices(id,data);arrays[Mesh.ARRAY_TEX_UV]=binding['uvs'];arrays[Mesh.ARRAY_INDEX]=binding['indices']
  mesh.clear_surfaces();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);entry['stamp']=stamp
 c.draw_mesh(mesh,RealismAssets.figure_texture(id),Transform2D.IDENTITY,tint)

static func portrait(c: CanvasItem,id: String,destination: Rect2) -> void:
 var texture:=RealismAssets.figure_texture(id);var frame:=RealismAssets.figure_frame(id)
 var h:=.53 if id in ['pooh','mickey','conan'] else .36
 var size:=Vector2(frame.size.y*h*destination.size.x/destination.size.y,frame.size.y*h)
 var source:=Rect2(frame.position+Vector2((frame.size.x-size.x)*.5,0),size)
 c.draw_texture_rect_region(texture,destination,source)

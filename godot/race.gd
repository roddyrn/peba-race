extends Node3D

const VERSION = "0.1.0"
const NAMES = ["VESPER", "BULWARK", "MISTRAL"]
const COLORS = [Color("#c53d35"), Color("#3b70b6"), Color("#27896b")]
const SPEEDS = [32.0, 26.0, 29.0]
const ACCELS = [24.0, 18.0, 21.0]
const TURNS = [2.9, 2.3, 2.6]
const COURSE = [Vector3(-31,0,21), Vector3(4,0,21), Vector3(30,0,17), Vector3(39,0,0), Vector3(33,0,-22), Vector3(12,0,-27), Vector3(0,0,-15), Vector3(-10,0,-6), Vector3(-22,0,-22), Vector3(-39,0,-13), Vector3(-42,0,7)]
var path_points: Array[Vector3] = []
var distances: Array[float] = []
var total_length = 0.0
var world: Node3D
var showroom: Node3D
var camera: Camera3D
var hud: Label
var menu: VBoxContainer
var control_layer: Control
var stick: Control
var knob: ColorRect
var brake_button: Button
var selected = 0
var preview: Node3D
var racers: Array[Dictionary] = []
var racing = false
var clock = 0.0
var countdown = 3.0
var touch_index = -1
var touch_heading = Vector2.ZERO
var touch_origin = Vector2.ZERO
var mouse_drag = false
var braking = false
var materials: Dictionary = {}
var rng = RandomNumberGenerator.new()

func mat(color: Color, rough: float = 0.7, metal: float = 0.0) -> StandardMaterial3D:
	var key = str(color) + str(rough) + str(metal)
	if materials.has(key):
		return materials[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	materials[key] = m
	return m

func mesh_at(parent: Node3D, mesh: Mesh, position_: Vector3, material: Material) -> MeshInstance3D:
	var n = MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = material
	n.position = position_
	parent.add_child(n)
	return n

func box(parent: Node3D, p: Vector3, size_: Vector3, m: Material) -> MeshInstance3D:
	var shape = BoxMesh.new()
	shape.size = size_
	return mesh_at(parent, shape, p, m)

func cylinder(parent: Node3D, p: Vector3, radius: float, height_: float, m: Material) -> MeshInstance3D:
	var shape = CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height_
	shape.radial_segments = 12
	return mesh_at(parent, shape, p, m)

func _ready() -> void:
	rng.seed = 1742
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#15212a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a8b7ca")
	env.ambient_light_energy = 0.75
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58,-32,0)
	sun.light_color = Color("#ffe4c4")
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 65
	add_child(sun)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 23
	add_child(camera)
	camera.current = true
	build_course()
	build_ui()
	show_garage()

func build_course() -> void:
	world = Node3D.new()
	add_child(world)
	var curve = Curve3D.new()
	for i in range(COURSE.size()):
		var p: Vector3 = COURSE[i]
		var tangent: Vector3 = (COURSE[(i+1)%COURSE.size()] - COURSE[(i+COURSE.size()-1)%COURSE.size()])*0.19
		curve.add_point(p,-tangent,tangent)
	var first: Vector3 = COURSE[0]
	var tan0: Vector3 = (COURSE[1]-COURSE[COURSE.size()-1])*0.19
	curve.add_point(first,-tan0,tan0)
	curve.bake_interval = 0.65
	var baked = curve.get_baked_points()
	for i in range(baked.size()-1):
		path_points.append(baked[i])
	for i in range(path_points.size()):
		distances.append(total_length)
		total_length += path_points[i].distance_to(path_points[(i+1)%path_points.size()])
	box(world,Vector3(0,-0.3,0),Vector3(118,0.5,90),mat(Color("#384b38")))
	road_strip(10.7,0.01,mat(Color("#555954")))
	road_strip(9.5,0.035,mat(Color("#252b30")))
	road_strip(8.6,0.06,asphalt_material())
	for i in range(0,path_points.size(),5):
		var p = path_points[i]
		var f = (path_points[(i+1)%path_points.size()]-p).normalized()
		var side = Vector3(-f.z,0,f.x)
		for sign_ in [-1,1]:
			var curb = box(world,p+side*4.55*sign_+Vector3.UP*0.10,Vector3(0.42,0.16,3.0),mat(Color("#b9b6a9") if (i/5)%2==0 else Color("#a73f35")))
			curb.rotation.y = atan2(f.x,f.z)
			if i%10==0:
				var guard = box(world,p+side*5.4*sign_+Vector3.UP*0.42,Vector3(0.16,0.48,3.1),mat(Color("#8e9da2"),0.42,0.6))
				guard.rotation.y = atan2(f.x,f.z)
	for i in range(170):
		var p = Vector3(rng.randf_range(-54,54),0,rng.randf_range(-40,40))
		if p.distance_to(path_points[nearest(p)])<7.6:
			continue
		var h = rng.randf_range(1.3,3.1)
		cylinder(world,p+Vector3.UP*h*0.26,0.16,h*0.52,mat(Color("#574438")))
		var crown = CylinderMesh.new()
		crown.top_radius = 0.05
		crown.bottom_radius = h*0.42
		crown.height = h
		crown.radial_segments = 7
		mesh_at(world,crown,p+Vector3.UP*h,mat(Color("#294737") if i%2==0 else Color("#3e5940")))
	for i in range(8):
		box(world,Vector3(-21+i*5,0.65,33),Vector3(4.6,1.3,5),mat(Color("#515d65"),0.5,0.2))
		box(world,Vector3(-21+i*5,1.38,33),Vector3(4.9,0.18,5.2),mat(Color("#9b9b91"),0.6,0.3))
	var start = path_points[0]
	for i in range(12):
		for j in range(2):
			box(world,start+Vector3(j*0.45,0.075,(i-5.5)*0.68),Vector3(0.45,0.025,0.68),mat(Color.WHITE if (i+j)%2==0 else Color("#101418")))

func asphalt_material() -> StandardMaterial3D:
	var noise = FastNoiseLite.new()
	noise.seed = 98
	noise.frequency = 0.35
	var image = Image.create(256,256,false,Image.FORMAT_RGB8)
	for y in range(256):
		for x in range(256):
			var v = 0.25 + noise.get_noise_2d(x,y)*0.10
			image.set_pixel(x,y,Color(v,v*1.04,v*1.07))
	image.generate_mipmaps()
	var m = StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(image)
	m.roughness = 0.92
	return m

func road_strip(width_: float, y: float, material: Material) -> void:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(path_points.size()):
		var j = (i+1)%path_points.size()
		var p = path_points[i]
		var q = path_points[j]
		var f = (path_points[(i+1)%path_points.size()]-path_points[(i+path_points.size()-1)%path_points.size()]).normalized()
		var g = (path_points[(j+1)%path_points.size()]-path_points[(j+path_points.size()-1)%path_points.size()]).normalized()
		var a = p+Vector3(-f.z,0,f.x)*width_*0.5+Vector3.UP*y
		var b = p-Vector3(-f.z,0,f.x)*width_*0.5+Vector3.UP*y
		var c = q+Vector3(-g.z,0,g.x)*width_*0.5+Vector3.UP*y
		var d = q-Vector3(-g.z,0,g.x)*width_*0.5+Vector3.UP*y
		for v in [a,b,c,b,d,c]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.x,v.z)*0.22)
			st.add_vertex(v)
	var mesh = st.commit()
	var m = material.duplicate() as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh_at(world,mesh,Vector3.ZERO,m)

func nearest(p: Vector3) -> int:
	var best = INF
	var idx = 0
	for i in range(path_points.size()):
		var d = p.distance_squared_to(path_points[i])
		if d < best:
			best = d
			idx = i
	return idx

func car_model(id: int, parent: Node3D, lights: bool) -> Node3D:
	var car = Node3D.new()
	parent.add_child(car)
	var paint = mat(COLORS[id],0.3,0.45)
	var rubber = mat(Color("#14191c"),0.93)
	var glass = mat(Color("#263e50"),0.18,0.48)
	var length_ = 2.7 if id==1 else 2.45
	var width_ = 1.42 if id==1 else 1.22
	box(car,Vector3(0,0.40,0),Vector3(width_,0.50,length_),paint)
	box(car,Vector3(0,0.72,-0.12),Vector3(width_*0.76,0.42,length_*0.48),glass)
	box(car,Vector3(0,0.94,-0.13),Vector3(width_*0.69,0.13,length_*0.28),paint)
	box(car,Vector3(0,0.62,0.72),Vector3(width_*0.83,0.15,0.78),paint)
	box(car,Vector3(0,0.35,length_*0.51),Vector3(width_*0.92,0.19,0.13),mat(Color("#24292c"),0.5,0.6))
	for side in [-1,1]:
		for z in [-0.8,0.8]:
			var tire = cylinder(car,Vector3(side*width_*0.49,0.27,z),0.28,0.22,rubber)
			tire.rotation.z = PI/2
			var hub = cylinder(car,Vector3(side*width_*0.57,0.27,z),0.16,0.035,mat(Color("#a2a7a8"),0.3,0.7))
			hub.rotation.z = PI/2
		var lamp = mat(Color("#fff0ba")).duplicate() as StandardMaterial3D
		lamp.emission_enabled = true
		lamp.emission = Color("#fff0b2")
		box(car,Vector3(side*width_*0.34,0.54,length_*0.51),Vector3(0.26,0.12,0.08),lamp)
		box(car,Vector3(side*width_*0.34,0.52,-length_*0.51),Vector3(0.25,0.11,0.08),mat(Color("#bd302a")))
		if lights:
			var light = SpotLight3D.new()
			light.position = Vector3(side*width_*0.34,0.56,length_*0.52)
			light.rotation_degrees = Vector3(-8,180,0)
			light.light_color = Color("#fff1c4")
			light.light_energy = 1.3
			light.spot_range = 11
			light.spot_angle = 29
			light.shadow_enabled = false
			car.add_child(light)
	if id==1:
		box(car,Vector3(0,1.05,0.13),Vector3(0.72,0.27,0.78),mat(Color("#4a535a"),0.5,0.65))
	elif id==0:
		box(car,Vector3(0,0.86,-1.05),Vector3(1.45,0.13,0.29),mat(Color("#23292d")))
	else:
		box(car,Vector3(0,0.68,0.75),Vector3(0.28,0.14,0.72),mat(Color("#c9d0ca"),0.4,0.6))
	return car

func build_ui() -> void:
	var layer = CanvasLayer.new()
	add_child(layer)
	var root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	hud = Label.new()
	hud.position = Vector2(18,12)
	hud.add_theme_font_size_override("font_size",19)
	hud.add_theme_color_override("font_outline_color",Color.BLACK)
	hud.add_theme_constant_override("outline_size",5)
	root.add_child(hud)
	menu = VBoxContainer.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	menu.position = Vector2(24,100)
	menu.custom_minimum_size = Vector2(240,0)
	root.add_child(menu)
	var title = Label.new()
	title.text = "PEBA RACE / GODOT"
	title.add_theme_font_size_override("font_size",26)
	menu.add_child(title)
	for i in range(3):
		var b = Button.new()
		b.text = NAMES[i]+"  ·  "+str(int(SPEEDS[i]*3.6))+" km/h"
		b.pressed.connect(select_car.bind(i))
		menu.add_child(b)
	var start = Button.new()
	start.text = "INICIAR CORRIDA"
	start.pressed.connect(start_race)
	menu.add_child(start)
	var note = Label.new()
	note.text = "Protótipo "+VERSION+"\nVisão superior · 3 voltas"
	menu.add_child(note)
	control_layer = Control.new()
	control_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(control_layer)
	stick = Control.new()
	stick.position = Vector2(24,390)
	stick.size = Vector2(120,120)
	stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	control_layer.add_child(stick)
	var base = ColorRect.new()
	base.color = Color("#48586b88")
	base.size = Vector2(120,120)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stick.add_child(base)
	knob = ColorRect.new()
	knob.color = Color("#b0c2d6cc")
	knob.size = Vector2(42,42)
	knob.position = Vector2(39,39)
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stick.add_child(knob)
	brake_button = Button.new()
	brake_button.text = "FREIO"
	brake_button.position = Vector2(800,410)
	brake_button.size = Vector2(130,90)
	brake_button.button_down.connect(func(): braking = true)
	brake_button.button_up.connect(func(): braking = false)
	control_layer.add_child(brake_button)
	var back = Button.new()
	back.text = "GARAGEM"
	back.position = Vector2(810,15)
	back.pressed.connect(show_garage)
	control_layer.add_child(back)

func select_car(id: int) -> void:
	selected = id
	if is_instance_valid(preview):
		preview.queue_free()
	preview = car_model(id,showroom,false)
	preview.position = Vector3(4,0.6,0)

func show_garage() -> void:
	racing = false
	touch_heading = Vector2.ZERO
	touch_index = -1
	mouse_drag = false
	braking = false
	for r in racers:
		r.node.queue_free()
	racers.clear()
	world.visible = false
	if is_instance_valid(showroom):
		showroom.queue_free()
	showroom = Node3D.new()
	add_child(showroom)
	box(showroom,Vector3(0,-0.3,0),Vector3(26,0.6,18),mat(Color("#263139"),0.4,0.3))
	cylinder(showroom,Vector3(4,0.2,0),3.1,0.4,mat(Color("#5b6873"),0.26,0.7))
	cylinder(showroom,Vector3(4,0.46,0),2.9,0.12,mat(Color("#303b43"),0.45,0.4))
	preview = null
	select_car(selected)
	camera.size = 15
	camera.position = Vector3(0,14,8)
	camera.look_at(Vector3.ZERO,Vector3.UP)
	menu.visible = true
	control_layer.visible = false
	hud.text = "GODOT "+VERSION

func start_race() -> void:
	if is_instance_valid(showroom):
		showroom.queue_free()
	preview = null
	world.visible = true
	menu.visible = false
	control_layer.visible = true
	clock = 0
	countdown = 3
	racing = true
	for i in range(6):
		var id = selected if i==0 else (i-1)%3
		var car = car_model(id,world,i==0)
		var idx = path_points.size()-5-int(i/2)*5
		var p = path_points[idx]
		var f = (path_points[(idx+1)%path_points.size()]-p).normalized()
		car.position = p+Vector3(-f.z,0,f.x)*(1.1 if i%2 else -1.1)
		car.rotation.y = atan2(f.x,f.z)
		racers.append({"node":car,"id":id,"speed":0.0,"idx":idx,"progress":distances[idx]-total_length,"finish":-1.0})
	camera.size = 20
	update_camera(1.0)

func _input(event: InputEvent) -> void:
	if not racing:
		return
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x<get_viewport().get_visible_rect().size.x*0.55 and touch_index==-1:
			touch_index=event.index
			touch_origin=event.position
		elif not event.pressed and event.index==touch_index:
			touch_index=-1
			touch_heading=Vector2.ZERO
	elif event is InputEventScreenDrag and event.index==touch_index:
		touch_heading=(event.position-touch_origin).limit_length(65)/65.0
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed and event.position.x<get_viewport().get_visible_rect().size.x*0.55:
			mouse_drag=true
			touch_origin=event.position
		elif not event.pressed:
			mouse_drag=false
			if touch_index==-1:
				touch_heading=Vector2.ZERO
	elif event is InputEventMouseMotion and mouse_drag and touch_index==-1:
		touch_heading=(event.position-touch_origin).limit_length(65)/65.0

func _physics_process(delta: float) -> void:
	if not racing:
		if is_instance_valid(preview):
			preview.rotate_y(delta*0.6)
		return
	if countdown>0:
		countdown-=delta
		hud.text="LARGADA  "+str(ceili(countdown))
		return
	clock += delta
	var direction = touch_heading
	var keyboard = Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	if keyboard.length()>0:
		direction=keyboard.normalized()
	knob.position=Vector2(39,39)+direction*35
	for i in range(racers.size()):
		var r = racers[i]
		var car: Node3D = r.node
		if r.finish>=0:
			continue
		var idx = nearest(car.position)
		var distance = car.position.distance_to(path_points[idx])
		var desired = direction
		if i!=0:
			var target = path_points[(idx+8)%path_points.size()]
			desired = Vector2(target.x-car.position.x,target.z-car.position.z).normalized()
		var throttle = desired.length()>0.17
		var brake = i==0 and (braking or Input.is_physical_key_pressed(KEY_SPACE))
		var max_speed: float = SPEEDS[r.id]*(0.48 if distance>4.5 else 1.0)
		if throttle:
			var heading = atan2(desired.x,desired.y)
			car.rotation.y=rotate_toward(car.rotation.y,heading,TURNS[r.id]*delta)
		var target_speed = max_speed if throttle and not brake else 0.0
		r.speed=move_toward(r.speed,target_speed,delta*(ACCELS[r.id] if throttle and not brake else 42.0 if brake else 9.0))
		car.position += Vector3(sin(car.rotation.y),0,cos(car.rotation.y))*r.speed*delta
		idx=nearest(car.position)
		var offset = car.position-path_points[idx]
		if offset.length()>5.4:
			car.position=path_points[idx]+offset.normalized()*5.4
			r.speed*=0.62
		var change: float = distances[idx]-distances[r.idx]
		if change>total_length*0.5:
			change-=total_length
		elif change< -total_length*0.5:
			change+=total_length
		if absf(change)<8:
			r.progress+=change
		r.idx=idx
		if r.progress>=total_length*3:
			r.finish=clock
		racers[i]=r
	for i in range(racers.size()):
		for j in range(i+1,racers.size()):
			var a: Node3D = racers[i].node
			var b: Node3D = racers[j].node
			var diff = a.position-b.position
			if diff.length()<1.5 and diff.length()>0.001:
				var correction = diff.normalized()*(1.5-diff.length())*0.5
				a.position+=correction
				b.position-=correction
	update_camera(delta)
	var p = racers[0]
	var rank=1
	for i in range(1,racers.size()):
		if racers[i].progress>p.progress:
			rank+=1
	hud.text="VOLTA %d/3  |  POS %d/6  |  %d km/h\n%.1f s  |  GODOT %s" % [clampi(int(p.progress/total_length)+1,1,3),rank,int(p.speed*3.6),clock,VERSION]
	if p.finish>=0:
		hud.text="CHEGADA  |  %dº  |  %.2f s" % [rank,p.finish]

func update_camera(delta: float) -> void:
	var p: Vector3 = racers[0].node.position
	var target = p+Vector3(0,25,0)
	camera.position=target if delta>=1 else camera.position.lerp(target,1-exp(-delta*7))
	camera.rotation_degrees=Vector3(-90,0,0)

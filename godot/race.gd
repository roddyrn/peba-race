extends Node3D

const VERSION = "0.2.2"
const NAMES = ["VESPER", "BULWARK", "MISTRAL"]
const COLORS = [Color("#c53d35"), Color("#3b70b6"), Color("#27896b")]
const SPEEDS = [16.0, 13.0, 14.5]
const ACCELS = [12.0, 9.0, 10.5]
const TURNS = [2.9, 2.3, 2.6]
const COURSE = [Vector3(-31,0,21), Vector3(4,0,21), Vector3(30,0,17), Vector3(39,0,0), Vector3(33,0,-22), Vector3(12,0,-27), Vector3(0,0,-15), Vector3(-10,0,-6), Vector3(-22,0,-22), Vector3(-39,0,-13), Vector3(-42,0,7)]
const TRACK_NAMES = ["RALLY CIRCUIT","CANYON DUNES","INDUSTRIAL NIGHT","ALPINE SUMMIT","HARBOR RUN","BLACK FOREST","FROST PEAK","INFERNO RIDGE"]
const LAND = ["#384b38","#97633e","#313942","#71817d","#50636d","#26382c","#a8bec8","#423334"]
const ROAD = ["#41464a","#9c7950","#343c45","#535b61","#3b454b","#39413b","#596e7b","#38343a"]
const PRICES = [500,550,525]
const HP = [110.0,180.0,138.0]
const GUN = [28,0,20]
const MISSILES = [0,3,2]
const MINES = [2,3,2]
const PILOTS = ["VOCÊ","RAZOR","KILO","NYX","BRUTUS","VIPER"]
const UPGRADES = ["Motor","Blindagem","Pneus","Canhão","Mísseis","Refrigeração"]
const COSTS = [180,150,120,135,190,160]
const POINTS = [10,7,5]
const PRIZES = [900,600,420,300,220,160]
var track_id = 0
var career: Dictionary = {"money":600,"owned":[false,false,false],"upgrades":[[0,0,0,0,0,0],[0,0,0,0,0,0],[0,0,0,0,0,0]],"rivals":[[0,0,0,0,0,0],[0,0,0,0,0,0],[0,0,0,0,0,0],[0,0,0,0,0,0],[0,0,0,0,0,0]],"scores":[0,0,0,0,0,0],"stages":{},"integrity":[1.0,1.0,1.0]}
var garage_info: Label
var buy_button: Button
var race_button: Button
var upgrade_buttons: Array[Button] = []
var stage_select: OptionButton
var result_panel: PanelContainer
var result_text: Label
var finish_wait = -1.0
var projectiles: Array[Dictionary] = []
var supplies: Array[Dictionary] = []
var pending_weapon = ""
var camera_mode=0
const CAMERA_NAMES=["SUPERIOR","PANORÂMICA","AÉREA INCLINADA","SEGUIMENTO"]
var camera_button: Button
var weapon_buttons: Array[Button]=[]
var touch_actions: Dictionary={}
var brake_touch=-1
var held_weapon=""
var ui_root: Control
var garage_scroll: ScrollContainer
var hud_panel: PanelContainer
var status_panel: PanelContainer
var race_meter: ProgressBar
var boost_meter: ProgressBar
var ui_size=Vector2(960,540)
var race_paused=false
var pause_button: Button
var map_display: Control
var map_path=PackedVector2Array()
var turbo_request = false
var sun_light: DirectionalLight3D
var world_env: Environment
var race_status: Label
var path_points: Array[Vector3] = []
var distances: Array[float] = []
var total_length = 0.0
var world: Node3D
var showroom: Node3D
var camera: Camera3D
var hud: Label
var menu: VBoxContainer
var home_panel: PanelContainer
var garage_panel: PanelContainer
var home_info: Label
var car_stats: Label
var car_buttons: Array[Button] = []
var showroom_page = "home"
var reset_dialog: ConfirmationDialog
var graphics_high = true
var control_layer: Control
var stick: Control
var knob: Panel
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
	load_career()
	rng.seed = 1742
	var env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#15212a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#a8b7ca")
	env.ambient_light_energy = 0.75
	var we = WorldEnvironment.new()
	world_env = env
	we.environment = env
	add_child(we)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58,-32,0)
	sun.light_color = Color("#ffe4c4")
	sun_light = sun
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
	show_home()

func course_for_track() -> Array:
	if track_id==0:
		return COURSE
	var layouts = [
		[],
		[[-34,23],[8,25],[38,15],[40,-6],[24,-25],[-3,-26],[-16,-8],[-30,-24],[-43,-12],[-42,9]],
		[[-35,24],[36,24],[40,11],[20,5],[20,-21],[-6,-25],[-12,-7],[-36,-7],[-43,9]],
		[[-36,23],[-8,24],[17,12],[35,23],[43,5],[34,-19],[11,-24],[-4,-11],[-20,-26],[-40,-17],[-32,3],[-43,15]],
		[[-39,25],[35,25],[43,10],[20,7],[20,-15],[1,-25],[-20,-24],[-25,-5],[-42,-5]],
		[[-35,22],[-11,25],[5,7],[23,23],[40,19],[43,-3],[25,-10],[22,-25],[0,-25],[-15,-10],[-27,-25],[-43,-12],[-31,5]],
		[[-36,25],[8,25],[38,15],[43,-4],[26,-20],[9,-9],[-3,-25],[-24,-25],[-32,-7],[-15,6],[-28,15],[-43,2]],
		[[-36,27],[0,27],[21,14],[40,26],[48,6],[32,-4],[13,4],[4,-11],[24,-16],[44,-16],[33,-31],[12,-25],[-4,-32],[-19,-16],[-8,-1],[-26,3],[-35,-18],[-48,-9],[-46,15]]
	]
	var points: Array = []
	for p in layouts[track_id]:
		points.append(Vector3(p[0],0,p[1]))
	return points

func build_course() -> void:
	if is_instance_valid(world):
		world.queue_free()
	path_points.clear()
	distances.clear()
	total_length=0.0
	rng.seed=1742+track_id*857
	var course = course_for_track()
	var dark = track_id in [2,5,7]
	world_env.ambient_light_energy=0.42 if dark else 0.75
	sun_light.light_energy=0.43 if dark else 1.05
	world = Node3D.new()
	add_child(world)
	var curve = Curve3D.new()
	for i in range(course.size()):
		var p: Vector3 = course[i]
		var tangent: Vector3 = (course[(i+1)%course.size()] - course[(i+course.size()-1)%course.size()])*0.19
		curve.add_point(p,-tangent,tangent)
	var first: Vector3 = course[0]
	var tan0: Vector3 = (course[1]-course[course.size()-1])*0.19
	curve.add_point(first,-tan0,tan0)
	curve.bake_interval = 0.65
	var baked = curve.get_baked_points()
	for i in range(baked.size()-1):
		path_points.append(baked[i])
	for i in range(path_points.size()):
		distances.append(total_length)
		total_length += path_points[i].distance_to(path_points[(i+1)%path_points.size()])
	box(world,Vector3(0,-0.3,0),Vector3(118,0.5,90),mat(Color(LAND[track_id])))
	road_strip(10.7,0.01,mat(Color("#555954")))
	road_strip(9.5,0.035,mat(Color("#252b30")))
	road_strip(8.6,0.06,asphalt_material())
	for i in range(0,path_points.size(),5):
		var p = path_points[i]
		var f = (path_points[(i+1)%path_points.size()]-p).normalized()
		var side = Vector3(-f.z,0,f.x)
		for sign_ in [-1,1]:
			var curb = box(world,p+side*4.55*sign_+Vector3.UP*0.10,Vector3(0.42,0.16,2.65),mat(Color("#b9b6a9") if (i/5)%2==0 else Color("#a73f35")))
			curb.rotation.y = atan2(f.x,f.z)
			if i%10==0:
				var guard = box(world,p+side*5.4*sign_+Vector3.UP*0.42,Vector3(0.16,0.48,3.0),mat(Color("#8e9da2"),0.42,0.6))
				guard.rotation.y = atan2(f.x,f.z)
	for i in range(170):
		var p = Vector3(rng.randf_range(-54,54),0,rng.randf_range(-40,40))
		if p.distance_to(path_points[nearest(p)])<7.6:
			continue
		var h = rng.randf_range(1.3,3.1)
		if track_id in [2,4]:
			var shed=box(world,p+Vector3.UP*0.65,Vector3(2.8,1.3,1.5),mat(Color("#687b87") if i%2==0 else Color("#885649"),0.55,0.3))
			shed.rotation.y=PI/2 if i%3==0 else 0.0
			continue
		if track_id in [1,7]:
			var rock = SphereMesh.new()
			rock.radius=h*0.45
			rock.height=h*0.65
			rock.radial_segments=7
			rock.rings=4
			var stone=mesh_at(world,rock,p+Vector3.UP*0.4,mat(Color("#79513c") if track_id==1 else Color("#4f4140")))
			stone.scale=Vector3(1.3,0.8,0.9)
			continue
		cylinder(world,p+Vector3.UP*h*0.26,0.16,h*0.52,mat(Color("#574438")))
		var crown = CylinderMesh.new()
		crown.top_radius = 0.05
		crown.bottom_radius = h*0.42
		crown.height = h
		crown.radial_segments = 7
		mesh_at(world,crown,p+Vector3.UP*h,mat(Color("#b7c8cd") if track_id in [3,6] and i%2==0 else Color("#294737") if i%2==0 else Color("#3e5940")))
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
			var v = noise.get_noise_2d(x,y)*0.12
			var c=Color(ROAD[track_id])
			image.set_pixel(x,y,Color(clampf(c.r+v,0,1),clampf(c.g+v,0,1),clampf(c.b+v,0,1)))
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
			light.light_energy = 2.8 if track_id in [2,5,7] else 1.2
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
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root=root
	root.theme = racing_theme()
	hud_panel=PanelContainer.new()
	hud_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud_panel.add_theme_stylebox_override("panel",ui_panel(Color("#101c2bdb"),Color("#536779"),9))
	root.add_child(hud_panel)
	hud=Label.new()
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud.add_theme_font_size_override("font_size",20)
	hud_panel.add_child(hud)
	status_panel=PanelContainer.new()
	status_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	status_panel.add_theme_stylebox_override("panel",ui_panel(Color("#101c2bdb"),Color("#536779"),9))
	root.add_child(status_panel)
	var stats=VBoxContainer.new()
	stats.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stats.add_theme_constant_override("separation",3)
	status_panel.add_child(stats)
	race_status=Label.new()
	race_status.mouse_filter=Control.MOUSE_FILTER_IGNORE
	race_status.add_theme_font_size_override("font_size",15)
	stats.add_child(race_status)
	race_meter=ProgressBar.new()
	race_meter.show_percentage=false
	race_meter.custom_minimum_size=Vector2(190,9)
	race_meter.mouse_filter=Control.MOUSE_FILTER_IGNORE
	race_meter.add_theme_stylebox_override("background",round_style(Color("#35414a"),4))
	race_meter.add_theme_stylebox_override("fill",round_style(Color("#67cb91"),4))
	stats.add_child(race_meter)
	boost_meter=ProgressBar.new()
	boost_meter.show_percentage=false
	boost_meter.custom_minimum_size=Vector2(190,8)
	boost_meter.mouse_filter=Control.MOUSE_FILTER_IGNORE
	boost_meter.add_theme_stylebox_override("background",round_style(Color("#35414a"),4))
	boost_meter.add_theme_stylebox_override("fill",round_style(Color("#55baf0"),4))
	stats.add_child(boost_meter)
	home_panel=PanelContainer.new()
	home_panel.position=Vector2(22,22)
	home_panel.size=Vector2(390,496)
	home_panel.add_theme_stylebox_override("panel",ui_panel(Color("#101c2bee"),Color("#42566a"),14))
	root.add_child(home_panel)
	var home_scroll=ScrollContainer.new()
	home_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	home_panel.add_child(home_scroll)
	var home=VBoxContainer.new()
	home.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	home.add_theme_constant_override("separation",7)
	home_scroll.add_child(home)
	var brand=Label.new()
	brand.text="PEBA RACE"
	brand.add_theme_font_size_override("font_size",40)
	brand.add_theme_color_override("font_color",Color("#f3f5f7"))
	home.add_child(brand)
	var edition=Label.new()
	edition.text="GODOT EDITION   /   PEBA CUP"
	edition.add_theme_font_size_override("font_size",15)
	edition.add_theme_color_override("font_color",Color("#ff9e4f"))
	home.add_child(edition)
	home_info=Label.new()
	home_info.add_theme_font_size_override("font_size",16)
	home.add_child(home_info)
	var intro=Label.new()
	intro.text="OITO CIRCUITOS · SEIS PILOTOS\nCORRIDAS DE COMBATE"
	intro.add_theme_color_override("font_color",Color("#91a8ba"))
	home.add_child(intro)
	var play=menu_button("INICIAR CAMPEONATO",true)
	play.pressed.connect(show_garage)
	home.add_child(play)
	var garage=menu_button("GARAGEM & OFICINA")
	garage.pressed.connect(show_garage)
	home.add_child(garage)
	var settings=menu_button("GRÁFICOS: ALTO")
	settings.pressed.connect(func():
		graphics_high=not graphics_high
		sun_light.shadow_enabled=graphics_high
		settings.text="GRÁFICOS: ALTO" if graphics_high else "GRÁFICOS: LEVE")
	home.add_child(settings)
	var reset=menu_button("NOVO CAMPEONATO")
	reset.pressed.connect(func(): reset_dialog.popup_centered())
	home.add_child(reset)
	var foot=Label.new()
	foot.text="VERSÃO "+VERSION+"   /   GODOT 4"
	foot.add_theme_color_override("font_color",Color("#778fa3"))
	home.add_child(foot)
	reset_dialog=ConfirmationDialog.new()
	reset_dialog.title="Novo campeonato"
	reset_dialog.dialog_text="Zerar a classificação e as etapas? Carros, dinheiro e upgrades serão mantidos."
	reset_dialog.confirmed.connect(reset_cup)
	root.add_child(reset_dialog)
	garage_panel=PanelContainer.new()
	garage_panel.position=Vector2(22,16)
	garage_panel.size=Vector2(414,508)
	garage_panel.add_theme_stylebox_override("panel",ui_panel(Color("#101c2bf5"),Color("#42566a"),12))
	root.add_child(garage_panel)
	var garage_layout=VBoxContainer.new()
	garage_layout.add_theme_constant_override("separation",5)
	garage_panel.add_child(garage_layout)
	var scroll=ScrollContainer.new()
	garage_scroll=scroll
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	garage_layout.add_child(scroll)
	menu=VBoxContainer.new()
	menu.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	menu.add_theme_constant_override("separation",5)
	scroll.add_child(menu)
	var heading=HBoxContainer.new()
	menu.add_child(heading)
	var title=Label.new()
	title.text="GARAGEM"
	title.add_theme_font_size_override("font_size",27)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	var home_back=menu_button("VOLTAR")
	home_back.pressed.connect(show_home)
	heading.add_child(home_back)
	var cars_row=HBoxContainer.new()
	menu.add_child(cars_row)
	for i in range(3):
		var button=menu_button(NAMES[i])
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.pressed.connect(select_car.bind(i))
		cars_row.add_child(button)
		car_buttons.append(button)
	garage_info=Label.new()
	garage_info.add_theme_font_size_override("font_size",15)
	menu.add_child(garage_info)
	car_stats=Label.new()
	car_stats.add_theme_font_size_override("font_size",14)
	car_stats.add_theme_color_override("font_color",Color("#b3c6d6"))
	menu.add_child(car_stats)
	buy_button=menu_button("COMPRAR",true)
	buy_button.pressed.connect(buy_or_repair)
	menu.add_child(buy_button)
	var section=Label.new()
	section.text="OFICINA  /  MELHORIAS PERMANENTES"
	section.add_theme_color_override("font_color",Color("#ffa45f"))
	menu.add_child(section)
	var upgrades=GridContainer.new()
	upgrades.columns=2
	upgrades.add_theme_constant_override("h_separation",5)
	menu.add_child(upgrades)
	for i in range(6):
		var button=menu_button("")
		button.add_theme_font_size_override("font_size",13)
		button.custom_minimum_size.y=30
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.pressed.connect(buy_upgrade.bind(i))
		upgrades.add_child(button)
		upgrade_buttons.append(button)
	stage_select=OptionButton.new()
	stage_select.custom_minimum_size.y=32
	for i in range(TRACK_NAMES.size()):
		stage_select.add_item(TRACK_NAMES[i],i)
	stage_select.item_selected.connect(func(i): track_id=i)
	garage_layout.add_child(stage_select)
	race_button=menu_button("INICIAR CORRIDA",true)
	race_button.pressed.connect(start_race)
	garage_layout.add_child(race_button)
	var fixed_back=menu_button("MENU PRINCIPAL")
	fixed_back.custom_minimum_size.y=30
	fixed_back.pressed.connect(show_home)
	garage_layout.add_child(fixed_back)
	home_panel.hide()
	garage_panel.hide()
	control_layer = Control.new()
	control_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(control_layer)
	control_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stick=Control.new()
	stick.size=Vector2(142,142)
	stick.mouse_filter=Control.MOUSE_FILTER_IGNORE
	control_layer.add_child(stick)
	var base=Panel.new()
	base.add_theme_stylebox_override("panel",ui_panel(Color("#1423348f"),Color("#7c9ab6"),71))
	base.size=Vector2(142,142)
	base.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stick.add_child(base)
	var inner=Panel.new()
	inner.add_theme_stylebox_override("panel",ui_panel(Color("#23384c44"),Color("#536b80"),54))
	inner.position=Vector2(17,17)
	inner.size=Vector2(108,108)
	inner.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stick.add_child(inner)
	knob=Panel.new()
	knob.add_theme_stylebox_override("panel",ui_panel(Color("#63849cc9"),Color("#e0edf6"),25))
	knob.size=Vector2(50,50)
	knob.position=Vector2(46,46)
	knob.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stick.add_child(knob)
	brake_button=race_control("FREIO",Color("#b34a36"))
	control_layer.add_child(brake_button)
	brake_button.button_down.connect(func(): braking=true)
	brake_button.button_up.connect(func(): braking=false)
	camera_button=race_control("CÂMERA",Color("#395b77"))
	control_layer.add_child(camera_button)
	camera_button.pressed.connect(cycle_camera)
	pause_button=race_control("PAUSAR",Color("#395b77"))
	control_layer.add_child(pause_button)
	pause_button.pressed.connect(toggle_pause)
	for i in range(4):
		var weapon=race_control(["CANHÃO","MÍSSIL","MINA","TURBO"][i],[Color("#a16736"),Color("#a8473b"),Color("#805e9c"),Color("#327a9e")][i])
		control_layer.add_child(weapon)
		weapon.pressed.connect(request_action.bind(i))
		weapon_buttons.append(weapon)
	var back=race_control("SAIR",Color("#394d60"))
	back.name="RaceExit"
	back.pressed.connect(show_garage)
	control_layer.add_child(back)
	map_display=Control.new()
	map_display.mouse_filter=Control.MOUSE_FILTER_IGNORE
	map_display.draw.connect(draw_minimap)
	control_layer.add_child(map_display)
	result_panel=PanelContainer.new()
	result_panel.position=Vector2(250,45)
	result_panel.size=Vector2(460,440)
	root.add_child(result_panel)
	var result_box=VBoxContainer.new()
	var result_scroll=ScrollContainer.new()
	result_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	result_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	result_panel.add_child(result_box)
	result_box.add_child(result_scroll)
	result_text=Label.new()
	result_text.add_theme_font_size_override("font_size",18)
	result_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	result_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	result_scroll.add_child(result_text)
	var next=Button.new()
	next.text="VOLTAR À GARAGEM"
	next.pressed.connect(show_garage)
	result_box.add_child(next)
	result_panel.hide()
	root.resized.connect(layout_ui)
	layout_ui.call_deferred()

func select_car(id: int) -> void:
	selected = id
	if is_instance_valid(preview):
		preview.queue_free()
	preview = car_model(id,showroom,false)
	preview.position = Vector3(4,0.58,0)
	preview.scale=Vector3.ONE*1.45
	refresh_garage()

func show_home() -> void:
	show_garage()
	showroom_page="home"
	home_panel.show()
	garage_panel.hide()
	refresh_garage()

func show_garage() -> void:
	showroom_page="garage"
	racing = false
	result_panel.hide()
	race_paused=false
	clear_touch_controls()
	hud_panel.hide()
	status_panel.hide()
	race_status.text=""
	clear_combat()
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
	build_showroom()
	world_env.ambient_light_energy=0.8
	sun_light.light_energy=0.95
	preview = null
	select_car(selected)
	camera.size = 11.8
	camera.position = Vector3(0,10,8)
	camera.look_at(Vector3(0,0,0),Vector3.UP)
	home_panel.hide()
	garage_panel.show()
	menu.visible=true
	control_layer.visible = false
	hud.text = ""
	layout_ui()

func start_race() -> void:
	if not career.owned[selected]:
		return
	build_course()
	finish_wait=-1.0
	if is_instance_valid(showroom):
		showroom.queue_free()
	preview = null
	world.visible = true
	home_panel.hide()
	garage_panel.hide()
	control_layer.visible = true
	hud_panel.show()
	status_panel.show()
	race_paused=false
	pause_button.text="PAUSAR"
	clear_touch_controls()
	build_minimap()
	layout_ui()
	clock = 0
	countdown = 3
	racing = true
	for i in range(6):
		var id = selected if i==0 else (i-1)%3
		var car = car_model(id,world,i==0 or track_id in [2,5,7])
		var idx = path_points.size()-5-int(i/2)*5
		var p = path_points[idx]
		var f = (path_points[(idx+1)%path_points.size()]-p).normalized()
		car.position = p+Vector3(-f.z,0,f.x)*(1.1 if i%2 else -1.1)
		car.rotation.y = atan2(f.x,f.z)
		var u: Array = career.upgrades[id] if i==0 else career.rivals[i-1]
		var health: float = HP[id]*(1.0+0.12*float(u[1]))
		racers.append({"node":car,"id":id,"speed":0.0,"idx":idx,"progress":distances[idx]-total_length,"finish":-1.0,"hp":health*float(career.integrity[id]) if i==0 else health,"max_hp":health,"lives":3,"gun":GUN[id]+int(u[3])*4 if GUN[id]>0 else 0,"missiles":MISSILES[id]+int(u[4]) if MISSILES[id]>0 else 0,"mines":MINES[id],"turbo":0.0,"boost":0.0,"cool":0.0,"dead":0.0,"kills":0,"hits":0,"u":u})
	spawn_supplies()
	update_camera(1.0)

func _input(event: InputEvent) -> void:
	if not racing:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if camera_button.get_global_rect().has_point(event.position):
				cycle_camera()
				get_viewport().set_input_as_handled()
				return
			if pause_button.get_global_rect().has_point(event.position):
				toggle_pause()
				get_viewport().set_input_as_handled()
				return
			if race_paused:
				return
			if brake_button.get_global_rect().grow(6).has_point(event.position):
				brake_touch=event.index
				braking=true
				get_viewport().set_input_as_handled()
				return
			for i in range(weapon_buttons.size()):
				if weapon_buttons[i].get_global_rect().grow(3).has_point(event.position):
					touch_actions[event.index]=i
					request_action(i)
					if i==0:
						held_weapon="gun"
					get_viewport().set_input_as_handled()
					return
			if touch_index==-1 and stick.get_global_rect().grow(24).has_point(event.position):
				touch_index=event.index
				touch_origin=stick.get_global_rect().get_center()
				touch_heading=(event.position-touch_origin).limit_length(64)/64.0
				get_viewport().set_input_as_handled()
		else:
			if event.index==brake_touch:
				brake_touch=-1
				braking=false
				get_viewport().set_input_as_handled()
			if touch_actions.has(event.index):
				if touch_actions[event.index]==0:
					held_weapon=""
				touch_actions.erase(event.index)
				get_viewport().set_input_as_handled()
			if event.index==touch_index:
				touch_index=-1
				touch_heading=Vector2.ZERO
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and event.index==touch_index:
		touch_heading=(event.position-touch_origin).limit_length(64)/64.0
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and touch_index==-1 and not race_paused:
		if event.pressed and stick.get_global_rect().grow(24).has_point(event.position):
			mouse_drag=true
			touch_origin=stick.get_global_rect().get_center()
			touch_heading=(event.position-touch_origin).limit_length(64)/64.0
			get_viewport().set_input_as_handled()
		elif not event.pressed and mouse_drag:
			mouse_drag=false
			touch_heading=Vector2.ZERO
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and mouse_drag and touch_index==-1:
		touch_heading=(event.position-touch_origin).limit_length(64)/64.0
		get_viewport().set_input_as_handled()

func clear_touch_controls() -> void:
	touch_index=-1
	brake_touch=-1
	braking=false
	mouse_drag=false
	touch_heading=Vector2.ZERO
	touch_actions.clear()
	held_weapon=""
	pending_weapon=""
	turbo_request=false

func toggle_pause() -> void:
	race_paused=not race_paused
	clear_touch_controls()
	pause_button.text="RETOMAR" if race_paused else "PAUSAR"

func cycle_camera() -> void:
	camera_mode=(camera_mode+1)%CAMERA_NAMES.size()
	camera_button.text="CÂMERA "+str(camera_mode+1)
	if racing:
		update_camera(1.0)

func _physics_process(delta: float) -> void:
	if racing and race_paused:
		return
	if racing and racers.size()>0 and (racers[0].finish>=0 or racers[0].lives<=0):
		for i in range(6):
			if racing:
				race_step(delta)
	else:
		race_step(delta)

func race_step(delta: float) -> void:
	if not racing:
		if is_instance_valid(preview):
			preview.rotate_y(delta*0.6)
		return
	if countdown>0:
		countdown-=delta
		hud.text="LARGADA  "+str(ceili(countdown))
		return
	clock += delta
	if held_weapon!="":
		pending_weapon=held_weapon
	combat_step(delta)
	var direction = touch_heading
	var keyboard = Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	if keyboard.length()>0:
		direction=keyboard.normalized()
	knob.position=Vector2(46,46)+direction*46
	for i in range(racers.size()):
		var r = racers[i]
		var car: Node3D = r.node
		if r.finish>=0 or r.lives<=0:
			continue
		if r.dead>0:
			r.dead-=delta
			if r.dead<=0:
				car.position=path_points[r.idx]
				car.visible=true
			continue
		var idx = nearest(car.position)
		var distance = car.position.distance_to(path_points[idx])
		var desired = direction
		if i==0 and camera_mode==3:
			desired=direction.rotated(-camera.rotation.y)
		if i!=0:
			var ahead=(idx+8)%path_points.size()
			var target=path_points[ahead]
			var tangent=(path_points[(ahead+1)%path_points.size()]-target).normalized()
			target+=Vector3(-tangent.z,0,tangent.x)*sin(float(i)*2.4)*1.65
			desired = Vector2(target.x-car.position.x,target.z-car.position.z).normalized()
		var throttle = desired.length()>0.17
		var brake = i==0 and (braking or Input.is_physical_key_pressed(KEY_SPACE))
		var max_speed: float = SPEEDS[r.id]*(1.0+0.065*float(r.u[0]))*(0.55+0.45*float(r.hp)/float(r.max_hp))*(0.48 if distance>4.5 else 1.0)*(1.5 if r.boost>0 else 1.0)
		if throttle:
			var heading = atan2(desired.x,desired.y)
			car.rotation.y=rotate_toward(car.rotation.y,heading,TURNS[r.id]*(1.0+0.045*float(r.u[2]))*delta)
		var target_speed = max_speed*clampf(desired.length(),0.0,1.0) if throttle and not brake else 0.0
		if i==0 and throttle:
			var alignment=absf(wrapf(atan2(desired.x,desired.y)-car.rotation.y,-PI,PI))
			target_speed*=lerpf(1.0,0.35,clampf(alignment/1.6,0,1))
		r.speed=move_toward(r.speed,target_speed,delta*(ACCELS[r.id]*(1.0+0.09*float(r.u[0])) if throttle and not brake else 28.0 if brake else 12.0))
		car.position += Vector3(sin(car.rotation.y),0,cos(car.rotation.y))*r.speed*delta
		idx=nearest(car.position)
		var offset = car.position-path_points[idx]
		if offset.length()>5.4:
			car.position=path_points[idx]+offset.normalized()*5.4
			r.speed*=0.62
			r.hits+=1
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
			if racers[i].finish<0 and racers[j].finish<0 and racers[i].lives>0 and racers[j].lives>0 and diff.length()<1.5 and diff.length()>0.001:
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
	race_status.text="INTEGRIDADE %d%%  ·  VIDAS %d\nTURBO %d%%  ·  %d FPS" % [int(100*p.hp/p.max_hp),p.lives,int(p.turbo),Engine.get_frames_per_second()]
	race_meter.value=100*p.hp/p.max_hp
	boost_meter.value=p.turbo
	weapon_buttons[0].text="CANHÃO\n"+str(p.gun)
	weapon_buttons[1].text="MÍSSIL\n"+str(p.missiles)
	weapon_buttons[2].text="MINA\n"+str(p.mines)
	weapon_buttons[3].text="TURBO\n"+("PRONTO" if p.turbo>=100 else str(int(p.turbo))+"%")
	weapon_buttons[0].modulate=Color.WHITE if p.gun>0 else Color("#84909a")
	weapon_buttons[1].modulate=Color.WHITE if p.missiles>0 else Color("#84909a")
	weapon_buttons[2].modulate=Color.WHITE if p.mines>0 else Color("#84909a")
	weapon_buttons[3].modulate=Color.WHITE if p.turbo>=100 else Color("#84909a")
	map_display.queue_redraw()
	if p.finish>=0 or p.lives<=0:
		if finish_wait<0:
			finish_wait=clock
		hud.text="FINALIZANDO ETAPA · 6x"
		var all_done=true
		for rival in racers:
			if rival.finish<0 and rival.lives>0:
				all_done=false
		if all_done or clock-finish_wait>120:
			finish_race()

func update_camera(delta: float) -> void:
	if racers.is_empty():
		return
	var car: Node3D=racers[0].node
	var p=car.position
	var forward=Vector3(sin(car.rotation.y),0,cos(car.rotation.y))
	var target=p+Vector3(0,25,0)
	var look=p
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	match camera_mode:
		0:
			camera.size=25
		1:
			camera.size=39
		2:
			camera.size=29
			target=p+Vector3(0,27,15)
		3:
			camera.size=22
			target=p-forward*12+Vector3.UP*19
			look=p+forward*4
	camera.position=target if delta>=1 else camera.position.lerp(target,1-exp(-delta*8))
	if camera_mode<=1:
		camera.rotation_degrees=Vector3(-90,0,0)
	else:
		camera.look_at(look,Vector3.UP)

func race_control(label_: String,color: Color) -> Button:
	var button=Button.new()
	button.text=label_
	button.focus_mode=Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size",15)
	var normal=round_style(Color(color.r,color.g,color.b,0.82),13)
	normal.set_border_width_all(1)
	normal.border_color=color.lightened(0.45)
	var pressed=round_style(color.lightened(0.24),13)
	pressed.set_border_width_all(2)
	pressed.border_color=Color.WHITE
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",normal)
	button.add_theme_stylebox_override("pressed",pressed)
	return button

func layout_ui() -> void:
	if not is_instance_valid(ui_root):
		return
	ui_size=get_viewport().get_visible_rect().size
	var w=ui_size.x
	var h=ui_size.y
	var portrait=w<h
	var panel_w=minf(w-24,420 if not portrait else 560)
	home_panel.position=Vector2(12,12) if not portrait else Vector2((w-panel_w)/2,12)
	home_panel.size=Vector2(panel_w,h-24 if not portrait else h*0.58)
	garage_panel.position=home_panel.position
	garage_panel.size=Vector2(panel_w,h-24 if not portrait else h*0.67)
	hud_panel.position=Vector2(10,10)
	hud_panel.size=Vector2(245,72)
	status_panel.position=Vector2(w-238,10)
	status_panel.size=Vector2(228,88)
	var control_y=h-152
	stick.position=Vector2(14,control_y)
	brake_button.position=Vector2(w-108,h-68)
	brake_button.size=Vector2(94,54)
	var x=w-210
	for i in range(4):
		weapon_buttons[i].position=Vector2(x+(i%2)*99,h-194+int(i/2)*63)
		weapon_buttons[i].size=Vector2(94,57)
	camera_button.position=Vector2(w-213,112)
	camera_button.size=Vector2(98,38)
	pause_button.position=Vector2(w-108,112)
	pause_button.size=Vector2(94,38)
	var exit_button=control_layer.get_node("RaceExit") as Button
	exit_button.position=Vector2(w-108,157)
	exit_button.size=Vector2(94,36)
	map_display.position=Vector2(12,94)
	map_display.size=Vector2(126,86)
	result_panel.position=Vector2(maxf(8,(w-480)/2),10)
	result_panel.size=Vector2(minf(480,w-16),h-20)

func build_minimap() -> void:
	map_path.clear()
	for i in range(0,path_points.size(),4):
		var p=path_points[i]
		map_path.append(Vector2(p.x,p.z)*1.05+Vector2(63,43))
	if map_path.size()>0:
		map_path.append(map_path[0])
	map_display.queue_redraw()

func draw_minimap() -> void:
	if not racing or map_path.size()<2:
		return
	map_display.draw_rect(Rect2(Vector2.ZERO,map_display.size),Color("#101c2bc0"))
	map_display.draw_polyline(map_path,Color("#9aadb9"),3.0,true)
	for i in range(racers.size()):
		var p: Vector3=racers[i].node.position
		map_display.draw_circle(Vector2(p.x,p.z)*1.05+Vector2(63,43),3.2 if i==0 else 2.4,Color("#ffbf69") if i==0 else Color("#d3e6f3"))

func round_style(color: Color,radius: int) -> StyleBoxFlat:
	var style=StyleBoxFlat.new()
	style.bg_color=color
	style.set_corner_radius_all(radius)
	return style

func load_career() -> void:
	if FileAccess.file_exists("user://peba_career.json"):
		var data=JSON.parse_string(FileAccess.get_file_as_string("user://peba_career.json"))
		if data is Dictionary and data.has("owned") and data.has("integrity"):
			career.merge(data,true)

func save_career() -> void:
	var f=FileAccess.open("user://peba_career.json",FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(career))

func refresh_garage() -> void:
	if not is_instance_valid(garage_info):
		return
	var u: Array=career.upgrades[selected]
	home_info.text="SALDO $%d   |   %d PTS\nCAMPEONATO %d/8 ETAPAS" % [career.money,career.scores[0],career.stages.size()]
	garage_info.text="%s  /  %s   ·   $%d" % [NAMES[selected],"ADQUIRIDO" if career.owned[selected] else "DISPONÍVEL",career.money]
	car_stats.text="VELOCIDADE %d km/h  ·  HP %d\nACELERAÇÃO %d  ·  DIREÇÃO %.2f\nTIROS %d  ·  MÍSSEIS %d  ·  MINAS %d\nINTEGRIDADE %d%%" % [int(SPEEDS[selected]*3.6*(1+0.065*float(u[0]))),int(HP[selected]*(1+0.12*float(u[1]))),int(ACCELS[selected]*(1+0.09*float(u[0]))),TURNS[selected]*(1+0.045*float(u[2])),GUN[selected],MISSILES[selected],MINES[selected],int(float(career.integrity[selected])*100)]
	for i in range(car_buttons.size()):
		car_buttons[i].add_theme_color_override("font_color",Color("#ffab62") if i==selected else Color("#e0eaf2"))
	var price: int=repair_cost() if career.owned[selected] else PRICES[selected]
	buy_button.text=("REPARAR" if career.owned[selected] else "COMPRAR")+" $"+str(price)
	buy_button.disabled=price==0 or career.money<price
	race_button.disabled=not career.owned[selected]
	race_button.text="INICIAR CORRIDA" if career.owned[selected] else "COMPRE O VEÍCULO PARA CORRER"
	for i in range(6):
		var cost: int=COSTS[i]*(int(u[i])+1)
		upgrade_buttons[i].text="%s %d/5 · $%d" % [UPGRADES[i],u[i],cost]
		upgrade_buttons[i].disabled=not career.owned[selected] or u[i]>=5 or career.money<cost or (i==3 and GUN[selected]==0) or (i==4 and MISSILES[selected]==0)
	stage_select.select(track_id)

func repair_cost() -> int:
	return roundi((1.0-float(career.integrity[selected]))*HP[selected]*4.5)

func buy_or_repair() -> void:
	var cost: int=repair_cost() if career.owned[selected] else PRICES[selected]
	if career.money>=cost:
		career.money-=cost
		career.owned[selected]=true
		career.integrity[selected]=1.0
		save_career()
		refresh_garage()

func buy_upgrade(i: int) -> void:
	var u: Array=career.upgrades[selected]
	var cost: int=COSTS[i]*(int(u[i])+1)
	if career.owned[selected] and u[i]<5 and career.money>=cost:
		career.money-=cost
		u[i]+=1
		save_career()
		refresh_garage()

func reset_cup() -> void:
	career.scores=[0,0,0,0,0,0]
	career.stages={}
	track_id=0
	save_career()
	refresh_garage()

func request_action(i: int) -> void:
	if i==3:
		turbo_request=true
	else:
		pending_weapon=["gun","missiles","mines"][i]

func clear_combat() -> void:
	for item in projectiles+supplies:
		if is_instance_valid(item.node):
			item.node.queue_free()
	projectiles.clear()
	supplies.clear()
	pending_weapon=""
	turbo_request=false

func spawn_supplies() -> void:
	for i in range(12):
		var p=path_points[int(path_points.size()*float(i+1)/13.0)]
		var kind=i%4
		var node=box(world,p+Vector3.UP*0.35,Vector3(0.7,0.5,0.7),mat([Color("#54c67c"),Color("#e7ad4e"),Color("#d76e41"),Color("#53bada")][kind]))
		supplies.append({"node":node,"kind":kind})

func fire_weapon(i: int,kind: String) -> void:
	var r=racers[i]
	if r.cool>0 or r[kind]<=0 or r.dead>0 or r.finish>=0 or r.lives<=0:
		return
	r[kind]-=1
	r.cool=0.22 if kind=="gun" else 1.2
	var car: Node3D=r.node
	var forward=Vector3(sin(car.rotation.y),0,cos(car.rotation.y))
	var node=box(world,car.position+forward*(-1.9 if kind=="mines" else 1.7)+Vector3.UP*0.4,Vector3(0.22,0.18,0.46),mat(Color("#ffbd5b") if kind!="mines" else Color("#c1524a")))
	projectiles.append({"node":node,"owner":i,"kind":kind,"velocity":forward*(48.0 if kind=="gun" else 34.0) if kind!="mines" else Vector3.ZERO,"life":12.0 if kind=="mines" else 1.4,"damage":11.0+2.0*float(r.u[3]) if kind=="gun" else 38.0+5.0*float(r.u[4]) if kind=="missiles" else 45.0})

func combat_step(delta: float) -> void:
	for i in range(racers.size()):
		var r=racers[i]
		r.cool=maxf(0,r.cool-delta)
		r.boost=maxf(0,r.boost-delta)
		if r.finish>=0 or r.lives<=0 or r.dead>0:
			continue
		r.turbo=minf(100,r.turbo+delta*4.0)
		if i==0:
			if Input.is_physical_key_pressed(KEY_E):
				pending_weapon="missiles"
			elif Input.is_physical_key_pressed(KEY_Q):
				pending_weapon="mines"
			elif Input.is_physical_key_pressed(KEY_F):
				pending_weapon="gun"
			if pending_weapon!="":
				fire_weapon(i,pending_weapon)
				pending_weapon=""
			if (turbo_request or Input.is_physical_key_pressed(KEY_SHIFT)) and r.turbo>=100:
				r.boost=3.0
				r.turbo=0.0
			turbo_request=false
		elif r.cool<=0 and rng.randf()<delta*0.4:
			var car: Node3D=r.node
			var forward=Vector3(sin(car.rotation.y),0,cos(car.rotation.y))
			for j in range(racers.size()):
				if i==j or racers[j].lives<=0 or racers[j].finish>=0:
					continue
				var offset: Vector3=racers[j].node.position-car.position
				if offset.length()<12 and offset.length()>2 and forward.dot(offset.normalized())>0.95:
					fire_weapon(i,"gun" if r.gun>0 else "missiles")
					break
		if i>0 and r.turbo>=100:
			r.turbo=0.0
			r.boost=2.0
	for k in range(projectiles.size()-1,-1,-1):
		var p=projectiles[k]
		p.life-=delta
		p.node.position+=p.velocity*delta
		for i in range(racers.size()):
			var r=racers[i]
			if i==p.owner or r.lives<=0 or r.dead>0 or r.finish>=0:
				continue
			if p.node.position.distance_to(r.node.position)<1.05:
				r.hp-=p.damage
				p.life=0
				if r.hp<=0:
					r.lives-=1
					racers[p.owner].kills+=1
					r.hp=r.max_hp if r.lives>0 else 0.0
					r.dead=2.0
					r.speed=0.0
					r.node.visible=false
				break
		if p.life<=0:
			p.node.queue_free()
			projectiles.remove_at(k)
	for k in range(supplies.size()-1,-1,-1):
		var item=supplies[k]
		for r in racers:
			if r.lives<=0 or r.dead>0 or r.finish>=0:
				continue
			if item.node.position.distance_to(r.node.position)<1.4:
				match int(item.kind):
					0: r.hp=minf(r.max_hp,r.hp+40.0)
					1: r.gun+=8 if GUN[r.id]>0 else 0
					2: r.missiles+=1 if MISSILES[r.id]>0 else 0
					3: r.turbo=minf(100,r.turbo+35.0)
				item.node.queue_free()
				supplies.remove_at(k)
				break

func finish_race() -> void:
	racing=false
	control_layer.hide()
	hud_panel.hide()
	status_panel.hide()
	clear_touch_controls()
	race_status.text=""
	var order: Array=[0,1,2,3,4,5]
	order.sort_custom(func(a,b):
		var x=racers[a]
		var y=racers[b]
		if x.finish>=0 and y.finish>=0:
			return x.finish<y.finish
		if x.finish>=0 or y.finish>=0:
			return x.finish>=0
		return x.progress>y.progress)
	var fresh=not career.stages.has(str(track_id))
	var pos=order.find(0)
	var reward: int=PRIZES[pos] if racers[0].lives>0 else 0
	reward+=int(racers[0].kills)*75
	career.money+=reward
	career.integrity[selected]=clampf(racers[0].hp/racers[0].max_hp,0.25,1.0)
	var summary="PEBA CUP · "+TRACK_NAMES[track_id]+"\n"
	for i in range(6):
		var idx: int=order[i]
		var points: int=POINTS[i] if i<3 and racers[idx].finish>=0 and fresh else 0
		career.scores[idx]+=points
		var time_text="%.2fs" % racers[idx].finish if racers[idx].finish>=0 else "NC"
		summary+="%d. %s  %s  +%d pts\n" % [i+1,PILOTS[idx],time_text,points]
	if fresh:
		career.stages[str(track_id)]=order
		if career.stages.size()<8:
			for i in range(1,6):
				if career.scores[i]>=career.scores[0]:
					continue
				var r=racers[i]
				var u: Array=career.rivals[i-1]
				var priority=[0,1,2,5,3,4]
				if r.hits>10:
					priority=[2,1,0,5,3,4]
				elif r.lives<3:
					priority=[1,0,2,5,3,4]
				var count=0
				for k in priority:
					if u[k]>=5 or (k==3 and GUN[r.id]==0) or (k==4 and MISSILES[r.id]==0):
						continue
					u[k]+=1
					count+=1
					if count==4:
						break
	var ranking: Array=[0,1,2,3,4,5]
	ranking.sort_custom(func(a,b): return career.scores[a]>career.scores[b])
	summary+="\nPRÊMIO $%d · CLASSIFICAÇÃO\n" % reward
	for i in ranking:
		summary+="%s %d pts\n" % [PILOTS[i],career.scores[i]]
	if career.stages.size()==8:
		summary+="\nCAMPEÃO: "+PILOTS[ranking[0]]
	else:
		for i in range(8):
			if not career.stages.has(str(i)):
				track_id=i
				break
	save_career()
	result_text.text=summary
	result_panel.show()
	hud.text="RESULTADO"

func ui_panel(bg: Color,edge: Color,radius: int) -> StyleBoxFlat:
	var style=round_style(bg,radius)
	style.set_border_width_all(1)
	style.border_color=edge
	style.content_margin_left=12
	style.content_margin_right=12
	style.content_margin_top=5
	style.content_margin_bottom=5
	return style

func racing_theme() -> Theme:
	var t=Theme.new()
	t.default_font_size=15
	t.set_color("font_color","Label",Color("#e3ebf2"))
	t.set_color("font_color","Button",Color("#e8f0f5"))
	t.set_color("font_disabled_color","Button",Color("#778695"))
	t.set_stylebox("normal","Button",ui_panel(Color("#213346"),Color("#52677c"),6))
	t.set_stylebox("hover","Button",ui_panel(Color("#30475b"),Color("#ff9c4f"),6))
	t.set_stylebox("pressed","Button",ui_panel(Color("#354b60"),Color("#ffab62"),6))
	t.set_stylebox("disabled","Button",ui_panel(Color("#172330"),Color("#303e4d"),6))
	t.set_stylebox("panel","PanelContainer",ui_panel(Color("#101b29f5"),Color("#52677c"),10))
	return t

func menu_button(label_: String,primary: bool=false) -> Button:
	var button=Button.new()
	button.text=label_
	button.custom_minimum_size.y=38
	if primary:
		button.add_theme_stylebox_override("normal",ui_panel(Color("#ad4c1e"),Color("#ffac62"),7))
		button.add_theme_stylebox_override("hover",ui_panel(Color("#d06122"),Color("#ffc38e"),7))
		button.add_theme_stylebox_override("pressed",ui_panel(Color("#8f3815"),Color("#ffb478"),7))
	return button

func build_showroom() -> void:
	var floor_mat=mat(Color("#263746"),0.55,0.3)
	var steel=mat(Color("#465b6c"),0.36,0.65)
	var black=mat(Color("#131f2a"),0.65,0.2)
	var accent=mat(Color("#ff9038"),0.5,0.2).duplicate() as StandardMaterial3D
	accent.emission_enabled=true
	accent.emission=Color("#ff6e24")
	accent.emission_energy_multiplier=1.6
	box(showroom,Vector3(0,-0.3,0),Vector3(28,0.5,22),floor_mat)
	for i in range(-7,8):
		box(showroom,Vector3(i*2,-0.035,0),Vector3(0.025,0.025,22),black)
	for i in range(-5,6):
		box(showroom,Vector3(0,-0.03,i*2),Vector3(28,0.025,0.025),black)
	var disc=CylinderMesh.new()
	disc.top_radius=3.1
	disc.bottom_radius=3.25
	disc.height=0.44
	disc.radial_segments=64
	mesh_at(showroom,disc,Vector3(4,0.2,0),steel)
	var ring=CylinderMesh.new()
	ring.top_radius=3.06
	ring.bottom_radius=3.06
	ring.height=0.08
	ring.radial_segments=64
	mesh_at(showroom,ring,Vector3(4,0.45,0),accent)
	var deck=CylinderMesh.new()
	deck.top_radius=2.94
	deck.bottom_radius=2.94
	deck.height=0.13
	deck.radial_segments=64
	mesh_at(showroom,deck,Vector3(4,0.51,0),black)
	for i in range(12):
		var a=float(i)*TAU/12
		var piece=box(showroom,Vector3(4+sin(a)*2.65,0.585,cos(a)*2.65),Vector3(0.12,0.025,0.28),steel)
		piece.rotation.y=a
	for x in [-2.0,9.0]:
		box(showroom,Vector3(x,0.02,0),Vector3(0.10,0.025,16),accent)
	for i in range(4):
		box(showroom,Vector3(1.8+i*2.0,1.4,-5.4),Vector3(1.75,2.8,0.35),black)
		box(showroom,Vector3(1.8+i*2.0,2.35,-5.15),Vector3(1.35,0.07,0.11),accent)
	for i in range(4):
		var tire=cylinder(showroom,Vector3(9.0,0.18+0.32*i,3.0),0.55,0.3,black)
		tire.rotation.y=0.2*i
	var fill=OmniLight3D.new()
	fill.position=Vector3(4,4.5,1)
	fill.light_color=Color("#b9daff")
	fill.light_energy=1.2
	fill.omni_range=12
	showroom.add_child(fill)

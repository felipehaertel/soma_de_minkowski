extends Node2D

const TYPE_OBSTACLE := 0
const TYPE_ROBOT := 1

var COLOR_OBST = Color(0.8, 0.3, 0.3, 0.4) # Vermelho/Marrom claro (Obstáculo)
var COLOR_ROB = Color(0.3, 0.6, 0.9, 0.4) # Azul (Robô)
var COLOR_OUT = Color(0.2, 0.9, 0.2, 0.25) # Cor para a Soma de Minkowski (Verde, representando C-Obstáculo)
var COLOR_EDGE = Color(0, 0, 0, 0.8)

var current_points: Array = []
var current_type := TYPE_OBSTACLE
var polygons: Array = []
var next_id := 1

var metrics: Array = []

var lbl_status: Label

func _ready():
	for botao in [
		$CanvasLayer/Control/AddObstaculo,
		$CanvasLayer/Control/AddRobo,
		$CanvasLayer/Control/FecharPoligono,
		$CanvasLayer/Control/CalcularMinkowski,
		$CanvasLayer/Control/ExportarCSV
	]:
		botao.mouse_filter = Control.MOUSE_FILTER_STOP
		
	lbl_status = $CanvasLayer/Control/Label
	$CanvasLayer/Control/AddObstaculo.pressed.connect(_on_add_obstacle_pressed)
	$CanvasLayer/Control/AddRobo.pressed.connect(_on_add_robot_pressed)
	$CanvasLayer/Control/FecharPoligono.pressed.connect(_on_close_polygon_pressed)
	$CanvasLayer/Control/CalcularMinkowski.pressed.connect(_on_calculate_minkowski_pressed)
	$CanvasLayer/Control/ExportarCSV.pressed.connect(_on_export_csv_pressed)
	lbl_status.text = "Clique esquerdo: adicionar ponto | Direito: remover último. Use os botões acima para selecionar o tipo e finalizar."

# Refatorado para _unhandled_input para evitar cliques acidentais nos botões
func _unhandled_input(event):
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var p = get_local_mouse_position()
		current_points.append(p)
		queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if current_points.size() > 0:
			current_points.pop_back()
			queue_redraw()

func _draw():
	var font = $CanvasLayer/Control.get_theme_font("font")
	var font_size = 16

	for poly in polygons:
		var pts = poly["points"]
		if pts.size() >= 3:
			var color = COLOR_OBST
			var text_prefix = ""
			if poly["type"] == TYPE_ROBOT:
				color = COLOR_ROB
			elif poly.get("is_minkowski", false):
				color = COLOR_OUT
				text_prefix = "C-" # Adiciona prefixo para C-Obstáculo
				
			draw_filled_polygon(pts, color)
			draw_poly_outline(pts)
			
			# Desenha o ID no centro para facilitar a identificação
			var center = Vector2.ZERO
			for p in pts: center += p
			center /= pts.size()
			
			var text_to_draw = text_prefix + str(poly["id"])
			
			draw_string(font, center + Vector2(5, 5), text_to_draw, 1, -1, font_size, Color.BLACK)
			
	if current_points.size() > 0:
		var current_color = COLOR_ROB if current_type == TYPE_ROBOT else COLOR_OBST
		draw_polyline(current_points, COLOR_EDGE, 2)
		for p in current_points:
			draw_circle(p, 4, current_color)

func draw_filled_polygon(points: PackedVector2Array, color: Color) -> void:
	draw_colored_polygon(points, color)

func draw_poly_outline(points: Array) -> void:
	var closed = points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, COLOR_EDGE, 2)

func _on_add_obstacle_pressed():
	current_type = TYPE_OBSTACLE
	lbl_status.text = "Modo: OBSTÁCULO (Vermelho). Clique na tela para adicionar vértices. Clique 'Fechar Polígono' para salvar."

func _on_add_robot_pressed():
	current_type = TYPE_ROBOT
	lbl_status.text = "Modo: ROBÔ (Azul). Clique na tela para adicionar vértices. Clique 'Fechar Polígono' para salvar."

func _on_close_polygon_pressed():
	if current_points.size() >= 3:
		var convex_pts = convex_hull(current_points)
		
		polygons.append({"points": convex_pts, "type": current_type, "id": next_id, "is_minkowski": false})
		next_id += 1
		current_points.clear()
		queue_redraw()
		lbl_status.text = "Polígono %d salvo (Convex Hull aplicado, %d vértices). Selecione o próximo tipo de polígono." % [next_id - 1, convex_pts.size()]
	else:
		lbl_status.text = "São necessários pelo menos 3 pontos para fechar o polígono."

func _on_calculate_minkowski_pressed():
	var new_polygons = []
	for p in polygons:
		if !p.get("is_minkowski", false):
			new_polygons.append(p)
	polygons = new_polygons
	metrics.clear()
	
	var obstacles = []
	var robots = []
	for p in polygons:
		if p["type"] == TYPE_OBSTACLE:
			obstacles.append(p)
		elif p["type"] == TYPE_ROBOT:
			robots.append(p)
			
	if obstacles.is_empty() or robots.is_empty():
		lbl_status.text = "Adicione pelo menos 1 obstáculo (Vermelho) e 1 robô (Azul) antes de calcular."
		return

	var t0_total = Time.get_ticks_msec()
	var minkowski_count = 0

	for ob in obstacles:
		for rb in robots:
			var t_start = Time.get_ticks_msec()
			
			var robot_centroid = Vector2.ZERO
			for p in rb["points"]:
				robot_centroid += p
			robot_centroid /= rb["points"].size()
			
			var negated_rb_points: Array = []
			for p in rb["points"]:
				negated_rb_points.append(-(p - robot_centroid))
			
			negated_rb_points.reverse()
			
			var res = minkowski_sum_convex(ob["points"], negated_rb_points)
			
			var t_end = Time.get_ticks_msec()
			var elapsed = t_end - t_start
			
			if res.size() >= 3:
				polygons.append({
					"points": res, 
					"type": null, 
					"id": next_id, 
					"is_minkowski": true
				})
				next_id += 1
				minkowski_count += 1
				
				metrics.append({
					"id_a": ob["id"],
					"id_b": rb["id"],
					"n_a_vertices": ob["points"].size(),
					"n_b_vertices": rb["points"].size(),
					"n_input_points": ob["points"].size() + rb["points"].size(),
					"n_vertices_output": res.size(),
					"time_ms": float(elapsed),
					"timestamp_ms": Time.get_unix_time_from_system()
				})

	var t1_total = Time.get_ticks_msec()
	var elapsed_total = t1_total - t0_total
	
	lbl_status.text = "Cálculo da Soma de Minkowski concluído! (%d C-Obstáculos gerados em %.2f ms). Os polígonos VERDES definem as áreas de colisão (apenas translação)." % [minkowski_count, float(elapsed_total)]
	queue_redraw()

func _on_export_csv_pressed():
	var csv_path = "user://minkowski_metrics.csv"
	var json_path = "user://minkowski_data.json"

	var csv_lines = []
	csv_lines.append("id_a,id_b,n_a_vertices,n_b_vertices,n_input_points,n_vertices_output,time_ms,timestamp_ms")
	for m in metrics:
		csv_lines.append("%d,%d,%d,%d,%d,%d,%.3f,%d" % [
			m["id_a"], m["id_b"], m["n_a_vertices"], m["n_b_vertices"],
			m["n_input_points"], m["n_vertices_output"], m["time_ms"], int(m["timestamp_ms"])
		])

	var f = FileAccess.open(csv_path, FileAccess.WRITE)
	if f:
		for line in csv_lines:
			f.store_line(line)
		f.close()

	var dump = {
		"metrics": metrics,
		"polygons": [],
		"pairwise_min_distances": pairwise_min_distances() # Tabela de distância
	}

	for p in polygons:
		var pts_arr = []
		for v in p["points"]:
			pts_arr.append([v.x, v.y])
		dump["polygons"].append({
			"id": p["id"], 
			"type": p["type"], 
			"is_minkowski": p.get("is_minkowski", false),
			"points": pts_arr
		})

	var f2 = FileAccess.open(json_path, FileAccess.WRITE)
	if f2:
		f2.store_string(JSON.stringify(dump, "\t"))
		f2.close()

	lbl_status.text = "Exportado CSV e JSON (incluindo tabela de distâncias) para user://"

func find_min_point(points: Array) -> Vector2:
	if points.is_empty(): return Vector2.ZERO
	var min_p = points[0]
	for i in range(1, points.size()):
		if _vec2_cmp(points[i], min_p) == -1:
			min_p = points[i]
	return min_p

func minkowski_sum_convex(A: Array, B: Array) -> Array:
	if A.size() < 3 or B.size() < 3:
		return []

	var start_a = find_min_point(A)
	var start_b = find_min_point(B)
	
	var start_index_a = A.find(start_a)
	var start_index_b = B.find(start_b)
			
	if start_index_a == -1 or start_index_b == -1: return []

	var sum_points = [start_a + start_b]
	var current_point = sum_points[0]
	
	var n_a = A.size()
	var n_b = B.size()
	
	var i = start_index_a # índice atual em A
	var j = start_index_b # índice atual em B
	
	var count_a = 0
	var count_b = 0
	
	while count_a < n_a or count_b < n_b:
		var next_edge: Vector2
		var advance_a = false
		var advance_b = false
		
		var edge_a = Vector2(0, 0)
		if count_a < n_a:
			var i_next = (i + 1) % n_a
			edge_a = A[i_next] - A[i]
		
		var edge_b = Vector2(0, 0)
		if count_b < n_b:
			var j_next = (j + 1) % n_b
			edge_b = B[j_next] - B[j]
		
		var choose_a: bool
		
		if count_a < n_a and count_b < n_b:
			var cross_prod = edge_a.cross(edge_b)
			
			if cross_prod > 0:
				choose_a = true
			elif cross_prod < 0:
				choose_a = false
			else: # Colinear
				next_edge = edge_a + edge_b
				advance_a = true
				advance_b = true
		elif count_a < n_a:
			choose_a = true
		elif count_b < n_b:
			choose_a = false
		else:
			break

		if !advance_a && !advance_b:
			if choose_a:
				next_edge = edge_a
				advance_a = true
			else:
				next_edge = edge_b
				advance_b = true
			
		current_point += next_edge
		sum_points.append(current_point)
		
		if advance_a:
			i = (i + 1) % n_a
			count_a += 1
		if advance_b:
			j = (j + 1) % n_b
			count_b += 1

	if sum_points.size() > 1 and sum_points[-1].distance_to(sum_points[0]) < 0.001:
		sum_points.pop_back()
		
	return sum_points

func convex_hull(points: Array) -> Array:
	if points.size() <= 1:
		return points.duplicate()
	var pts = points.duplicate()
	pts.sort_custom(Callable(self, "_vec2_cmp"))
	var lower = []
	for p in pts:
		while lower.size() >= 2 and cross(lower[-2], lower[-1], p) <= 0:
			lower.pop_back()
		lower.append(p)
	var upper = []
	for i in range(pts.size() - 1, -1, -1):
		var p = pts[i]
		while upper.size() >= 2 and cross(upper[-2], upper[-1], p) <= 0:
			upper.pop_back()
		upper.append(p)
	
	lower.pop_back()
	upper.pop_back()
	return lower + upper

func _vec2_cmp(a: Vector2, b: Vector2):
	if a.x == b.x:
		if a.y < b.y:
			return -1
		elif a.y > b.y:
			return 1
		else:
			return 0
	return -1 if a.x < b.x else 1

func cross(a: Vector2, b: Vector2, c: Vector2) -> float:
	return (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)

func pairwise_min_distances() -> Array:
	var input_polygons = []
	for p in polygons:
		if p.get("is_minkowski", false) == false:
			input_polygons.append(p)
			
	var res = []
	for i in range(input_polygons.size()):
		for j in range(i + 1, input_polygons.size()):
			var p_i = input_polygons[i]
			var p_j = input_polygons[j]
			
			var is_ob_rob_pair = (p_i["type"] == TYPE_OBSTACLE and p_j["type"] == TYPE_ROBOT) or \
								 (p_i["type"] == TYPE_ROBOT and p_j["type"] == TYPE_OBSTACLE)
			
			if is_ob_rob_pair:
				var a = p_i["points"]
				var b = p_j["points"]
				var d = polygon_min_distance(a, b)
				
				res.append({
					"id_a": p_i["id"],
					"type_a": "Obstacle" if p_i["type"] == TYPE_OBSTACLE else "Robot",
					"id_b": p_j["id"],
					"type_b": "Obstacle" if p_j["type"] == TYPE_OBSTACLE else "Robot",
					"min_dist": d
				})
	return res

func polygon_min_distance(A: Array, B: Array) -> float:
	if A.is_empty() or B.is_empty():
		return 1e9
	var min_d = 1e9
	for i in range(A.size()):
		var a1 = A[i]
		var a2 = A[(i + 1) % A.size()]
		for j in range(B.size()):
			var b1 = B[j]
			var b2 = B[(j + 1) % B.size()]
			var d = segment_segment_distance(a1, a2, b1, b2)
			if d < min_d:
				min_d = d
	return min_d

func segment_segment_distance(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	if segments_intersect(a, b, c, d):
		return 0.0
	var da = point_segment_distance(a, b, c)
	var db = point_segment_distance(a, b, d)
	var dc = point_segment_distance(c, d, a)
	var dd = point_segment_distance(c, d, b)
	return min(da, min(db, min(dc, dd)))

func point_segment_distance(a: Vector2, b: Vector2, p: Vector2) -> float:
	var ab = b - a
	var ap = p - a
	var denom = ab.length_squared()
	var t = 0.0
	if denom > 0.0:
		t = ab.dot(ap) / denom
	t = clamp(t, 0.0, 1.0)
	var proj = a + ab * t
	return proj.distance_to(p)

func segments_intersect(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	var o1 = _orient(a, b, c)
	var o2 = _orient(a, b, d)
	var o3 = _orient(c, d, a)
	var o4 = _orient(c, d, b)
	return o1 * o2 < 0 and o3 * o4 < 0

func _orient(p: Vector2, q: Vector2, r: Vector2) -> float:
	return (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x)

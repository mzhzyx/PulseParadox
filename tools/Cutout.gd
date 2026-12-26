extends SceneTree
## 立绘抠图工具：白底 → 透明 PNG
##
## 算法（纯像素运算，不依赖任何外部服务）：
##  1. 边缘屏障：Sobel 式梯度高于阈值的像素视为「墙」——轮廓黑线、发际线都算
##     这一步专治「白角色站在白背景上」：零的白发与背景同色，
##     纯颜色判定必然误吞，但它的轮廓线梯度极高，能挡住 flood fill
##  2. 从图像四边界向内 flood fill，标记「与边界连通 + 够白 + 非墙」的像素为背景
##     角色内部的白（眼白、白衫、白发）被轮廓墙围住，不会被吞
##  3. 背景 mask 可分离膨胀 DILATE_R 像素 —— 吃掉角色外缘的浅色残留（光晕）
##  4. 膨胀结果做可分离 box blur 羽化 —— 边缘 alpha 平滑，消除锯齿
##  5. alpha = 1 - mask
##  6. 裁剪到前景外接矩形（留 PAD 余量）
##
## 运行：godot --headless --script res://tools/Cutout.gd

const SRC_DIR := "res://assets/art/portrait_src/"
const OUT_DIR := "res://assets/art/portrait/"
const NAMES: Array = ["linche", "zero", "suwei", "verity", "echo"]

const LEAN_MIN := 246.0   # 三通道均值下限
                          # 关键：背景实测 252-253，白发/白衣实测 208-233
                          # 阈值取 246 落在两者之间 —— 白发不会被误判为背景
const SAT_MAX := 46.0     # 通道极差上限（够灰才算背景白，避免吃掉彩色）
const GRAD_MAX := 16.0    # 梯度屏障阈值（敏感 —— 白大褂的淡轮廓线也要能成"墙"）
const WALL_R := 2         # 墙膨胀半径 —— 堵住轮廓线的抗锯齿缝隙，
                          # 否则 flood fill 会从缝隙钻进白衣服内部把它啃穿
const DILATE_R := 4       # 背景膨胀半径（吃掉抗锯齿浅色边缘 → 去白边）
const FEATHER_R := 2      # 羽化半径
const PAD := 8            # 裁剪留白


func _init() -> void:
	for n in NAMES:
		_cut(str(n))
	quit()


func _cut(name: String) -> void:
	var img := Image.load_from_file(SRC_DIR + name + ".jpg")
	if img == null:
		push_error("无法读取立绘源图: " + name)
		return
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var n := w * h
	var px := img.get_data()

	# ---------------------------------------------------------- 0. 梯度屏障
	# 轮廓线/发际线梯度极高 —— 把它当"墙"，白角色站在白背景上也不会被吞掉
	var wall := PackedByteArray()
	wall.resize(n)
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var i := y * w + x
			if _grad(px, w, i) > GRAD_MAX:
				wall[i] = 1
	# 墙膨胀：堵住抗锯齿造成的针孔缝隙
	# 否则 flood fill 会沿缝隙钻进白衣服/白发内部，把它啃穿成透明
	wall = _dilate(wall, w, h, WALL_R)

	# ---------------------------------------------------------- 1. flood fill
	var bg := PackedByteArray()
	bg.resize(n)
	var stack := PackedInt32Array()
	for x in range(w):
		stack.append(x)
		stack.append((h - 1) * w + x)
	for y in range(h):
		stack.append(y * w)
		stack.append(y * w + w - 1)
	while stack.size() > 0:
		var last := stack.size() - 1
		var i: int = stack[last]
		stack.remove_at(last)
		if bg[i] == 1:
			continue
		if wall[i] == 1:
			continue
		if not _is_white(px, i):
			continue
		bg[i] = 1
		var x := i % w
		var y := i / w
		if x > 0:
			stack.append(i - 1)
		if x < w - 1:
			stack.append(i + 1)
		if y > 0:
			stack.append(i - w)
		if y < h - 1:
			stack.append(i + w)

	# ---------------------------------------------------------- 2. 可分离膨胀
	var dil := _dilate(bg, w, h, DILATE_R)

	# ---------------------------------------------------------- 3. 可分离 box blur
	var soft := _blur(dil, w, h, FEATHER_R)

	# ---------------------------------------------------------- 4/5. 写 alpha + 裁剪
	var out := PackedByteArray()
	out.resize(n * 4)
	var minx := w
	var maxx := -1
	var miny := h
	var maxy := -1
	for y in range(h):
		for x in range(w):
			var i := y * w + x
			var o := i * 4
			var a := 255 - int(round(soft[i] * 255.0))
			if a < 0:
				a = 0
			elif a > 255:
				a = 255
			out[o] = px[o]
			out[o + 1] = px[o + 1]
			out[o + 2] = px[o + 2]
			out[o + 3] = a
			if a > 6:
				if x < minx:
					minx = x
				if x > maxx:
					maxx = x
				if y < miny:
					miny = y
				if y > maxy:
					maxy = y
	if maxx < 0:
		push_error("前景为空，抠图失败: " + name)
		return

	var res := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out)
	minx = maxi(0, minx - PAD)
	miny = maxi(0, miny - PAD)
	var cw := mini(w, maxx + 1 + PAD) - minx
	var ch := mini(h, maxy + 1 + PAD) - miny
	var cropped := res.get_region(Rect2i(minx, miny, cw, ch))
	# 透明背景会丢颜色精度，统一转到 RGBA8
	cropped.convert(Image.FORMAT_RGBA8)
	var heli := 0
	var zero_a := 0
	var semi := 0
	for i in range(n):
		var a := out[i * 4 + 3]
		if a <= 2:
			zero_a += 1
		elif a >= 253:
			heli += 1
		else:
			semi += 1

	var err := cropped.save_png(OUT_DIR + name + ".png")
	if err != OK:
		push_error("保存失败: " + name)
		return
	print("✓ ", name, "  源 ", w, "x", h, " → 前景 ", cw, "x", ch,
		"  裁切偏移 ", minx, ",", miny,
		"  | 全透 ", zero_a, " 全实 ", heli, " 半透 ", semi)


## 近白判定：够亮 + 低饱和（避免吃掉彩色像素）
func _is_white(px: PackedByteArray, i: int) -> bool:
	var o := i * 4
	var r := px[o]
	var g := px[o + 1]
	var b := px[o + 2]
	var mn := mini(mini(r, g), b)
	var mx := maxi(maxi(r, g), b)
	if float(r + g + b) < LEAN_MIN * 3.0:
		return false
	if float(mx - mn) > SAT_MAX:
		return false
	return true


## 中心像素与四邻的亮度跳变（Sobel 简化版，够用于"是不是轮廓线"）
func _grad(px: PackedByteArray, w: int, i: int) -> float:
	var c := _lum(px, i)
	var l := _lum(px, i - 1)
	var r := _lum(px, i + 1)
	var u := _lum(px, i - w)
	var d := _lum(px, i + w)
	var gx := absf(r - l)
	var gy := absf(d - u)
	# 与四邻的绝对差之和，能同时捕捉细线和粗边
	var flat := (absf(c - l) + absf(c - r) + absf(c - u) + absf(c - d)) * 0.5
	return maxf(sqrt(gx * gx + gy * gy), flat)


func _lum(px: PackedByteArray, i: int) -> float:
	var o := i * 4
	return float(px[o] + px[o + 1] + px[o + 2]) / 3.0


## 可分离膨胀：先水平扫，再垂直扫 —— O(w*h*r) 而非 O(w*h*r^2)
func _dilate(src: PackedByteArray, w: int, h: int, r: int) -> PackedByteArray:
	var tmp := PackedByteArray()
	tmp.resize(w * h)
	for y in range(h):
		var row := y * w
		for x in range(w):
			var hit := 0
			for d in range(-r, r + 1):
				var xx := clampi(x + d, 0, w - 1)
				if src[row + xx] == 1:
					hit = 1
					break
			tmp[row + x] = hit
	var out := PackedByteArray()
	out.resize(w * h)
	for x in range(w):
		for y in range(h):
			var hit := 0
			for d in range(-r, r + 1):
				var yy := clampi(y + d, 0, h - 1)
				if tmp[yy * w + x] == 1:
					hit = 1
					break
			out[y * w + x] = hit
	return out


## 可分离 box blur（滑动窗口）：把 0/1 mask 变成 0..1 的软 alpha
func _blur(src: PackedByteArray, w: int, h: int, r: int) -> PackedFloat32Array:
	var inv := 1.0 / float(2 * r + 1)
	var hb := PackedFloat32Array()
	hb.resize(w * h)
	for y in range(h):
		var row := y * w
		var acc := 0.0
		for k in range(-r, r + 1):
			acc += float(src[row + clampi(k, 0, w - 1)])
		hb[row] = acc * inv
		for x in range(1, w):
			acc += float(src[row + clampi(x + r, 0, w - 1)])
			acc -= float(src[row + clampi(x - r - 1, 0, w - 1)])
			hb[row + x] = acc * inv
	var out := PackedFloat32Array()
	out.resize(w * h)
	for x in range(w):
		var acc2 := 0.0
		for k in range(-r, r + 1):
			acc2 += hb[clampi(k, 0, h - 1) * w + x]
		out[x] = acc2 * inv
		for y in range(1, h):
			acc2 += hb[clampi(y + r, 0, h - 1) * w + x]
			acc2 -= hb[clampi(y - r - 1, 0, h - 1) * w + x]
			out[y * w + x] = acc2 * inv
	return out

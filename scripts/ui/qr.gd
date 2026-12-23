extends RefCounted
## v1.5: generador de códigos QR (modo bytes, corrección M, versiones 1 a 6: hasta 106 caracteres).
## Sirve para que la tablet abra la pantalla en vivo apuntando la cámara al menú de pausa.
## Basado en el estándar ISO/IEC 18004 (mismo método que la biblioteca de Nayuki, reescrito en GDScript).
## Uso: var m := QR.encode("http://192.168.1.5:8765")  -> Array de filas (Array[bool]); [] si no cabe.

## versión -> [total de codewords, codewords de corrección por bloque, bloques]
const SPEC := {
	1: [26, 10, 1], 2: [44, 16, 1], 3: [70, 26, 1], 4: [100, 18, 2], 5: [134, 24, 2], 6: [172, 16, 4],
}
const ALIGN := {1: [], 2: [6, 18], 3: [6, 22], 4: [6, 26], 5: [6, 30], 6: [6, 34]}


static func encode(text: String) -> Array:
	var bytes := text.to_utf8_buffer()
	for v in range(1, 7):
		var total: int = SPEC[v][0]
		var ec: int = SPEC[v][1]
		var blocks: int = SPEC[v][2]
		var data_cw := total - ec * blocks
		if 4 + 8 + 8 * bytes.size() <= data_cw * 8:
			return _build(v, bytes, data_cw, ec, blocks)
	return []


static func _build(ver: int, bytes: PackedByteArray, data_cw: int, ec: int, blocks: int) -> Array:
	# 1) bits: modo bytes (0100), longitud (8 bits), datos, terminador, relleno
	var bits: Array[int] = []
	_push(bits, 4, 4)
	_push(bits, bytes.size(), 8)
	for b in bytes:
		_push(bits, b, 8)
	var cap := data_cw * 8
	_push(bits, 0, mini(4, cap - bits.size()))
	while bits.size() % 8 != 0:
		bits.append(0)
	var data: Array[int] = []
	for i in range(0, bits.size(), 8):
		var v := 0
		for j in 8:
			v = (v << 1) | bits[i + j]
		data.append(v)
	var pad := 0xEC
	while data.size() < data_cw:
		data.append(pad)
		pad = 0x11 if pad == 0xEC else 0xEC
	# 2) corrección de errores por bloque e intercalado
	var per := data_cw / blocks
	var div := _rs_divisor(ec)
	var dblocks: Array = []
	var eblocks: Array = []
	for b in blocks:
		var d: Array[int] = []
		for i in per:
			d.append(data[b * per + i])
		dblocks.append(d)
		eblocks.append(_rs_remainder(d, div))
	var cw: Array[int] = []
	for i in per:
		for b in blocks:
			cw.append(dblocks[b][i])
	for i in ec:
		for b in blocks:
			cw.append(eblocks[b][i])
	# 3) matriz
	var size := ver * 4 + 17
	var mods: Array = []
	var fn: Array = []
	for y in size:
		var row: Array[bool] = []
		var frow: Array[bool] = []
		row.resize(size)
		frow.resize(size)
		row.fill(false)
		frow.fill(false)
		mods.append(row)
		fn.append(frow)
	_function_patterns(ver, size, mods, fn)
	_draw_codewords(cw, size, mods, fn)
	# 4) máscara con menor penalización
	var best: Array = []
	var best_pen := 1 << 30
	for mask in 8:
		var m := _copy(mods)
		_apply_mask(mask, size, m, fn)
		_format_bits(mask, size, m, fn)
		var pen := _penalty(size, m)
		if pen < best_pen:
			best_pen = pen
			best = m
	return best


static func _push(bits: Array[int], val: int, n: int) -> void:
	for i in range(n - 1, -1, -1):
		bits.append((val >> i) & 1)


static func _copy(m: Array) -> Array:
	var out: Array = []
	for row in m:
		out.append((row as Array).duplicate())
	return out


static func _set_fn(mods: Array, fn: Array, x: int, y: int, dark: bool) -> void:
	mods[y][x] = dark
	fn[y][x] = true


static func _function_patterns(ver: int, size: int, mods: Array, fn: Array) -> void:
	for i in size:   # patrones de sincronía
		_set_fn(mods, fn, 6, i, i % 2 == 0)
		_set_fn(mods, fn, i, 6, i % 2 == 0)
	for c in [[3, 3], [size - 4, 3], [3, size - 4]]:   # buscadores + separadores
		for dy in range(-4, 5):
			for dx in range(-4, 5):
				var x: int = c[0] + dx
				var y: int = c[1] + dy
				if x >= 0 and x < size and y >= 0 and y < size:
					var d := maxi(absi(dx), absi(dy))
					_set_fn(mods, fn, x, y, d != 2 and d != 4)
	var pos: Array = ALIGN[ver]
	for i in pos.size():   # alineación
		for j in pos.size():
			if (i == 0 and j == 0) or (i == 0 and j == pos.size() - 1) or (i == pos.size() - 1 and j == 0):
				continue
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					_set_fn(mods, fn, pos[i] + dx, pos[j] + dy, maxi(absi(dx), absi(dy)) != 1)
	_format_bits(0, size, mods, fn)   # reserva el área (se reescribe con la máscara elegida)


static func _format_bits(mask: int, size: int, mods: Array, fn: Array) -> void:
	var data := (0 << 3) | mask   # nivel M = 00
	var rem := data
	for i in 10:
		rem = (rem << 1) ^ ((rem >> 9) * 0x537)
	var bits := ((data << 10) | rem) ^ 0x5412
	for i in range(0, 6):
		_set_fn(mods, fn, 8, i, (bits >> i) & 1 == 1)
	_set_fn(mods, fn, 8, 7, (bits >> 6) & 1 == 1)
	_set_fn(mods, fn, 8, 8, (bits >> 7) & 1 == 1)
	_set_fn(mods, fn, 7, 8, (bits >> 8) & 1 == 1)
	for i in range(9, 15):
		_set_fn(mods, fn, 14 - i, 8, (bits >> i) & 1 == 1)
	for i in range(0, 8):
		_set_fn(mods, fn, size - 1 - i, 8, (bits >> i) & 1 == 1)
	for i in range(8, 15):
		_set_fn(mods, fn, 8, size - 15 + i, (bits >> i) & 1 == 1)
	_set_fn(mods, fn, 8, size - 8, true)   # módulo oscuro fijo


static func _draw_codewords(cw: Array[int], size: int, mods: Array, fn: Array) -> void:
	var i := 0
	var total := cw.size() * 8
	var right := size - 1
	while right >= 1:
		if right == 6:
			right = 5
		for vert in size:
			for j in 2:
				var x := right - j
				var upward := ((right + 1) & 2) == 0
				var y := size - 1 - vert if upward else vert
				if not fn[y][x] and i < total:
					mods[y][x] = ((cw[i >> 3] >> (7 - (i & 7))) & 1) == 1
					i += 1
		right -= 2


static func _apply_mask(mask: int, size: int, mods: Array, fn: Array) -> void:
	for y in size:
		for x in size:
			if fn[y][x]:
				continue
			var inv := false
			match mask:
				0: inv = (x + y) % 2 == 0
				1: inv = y % 2 == 0
				2: inv = x % 3 == 0
				3: inv = (x + y) % 3 == 0
				4: inv = (x / 3 + y / 2) % 2 == 0
				5: inv = x * y % 2 + x * y % 3 == 0
				6: inv = (x * y % 2 + x * y % 3) % 2 == 0
				7: inv = ((x + y) % 2 + x * y % 3) % 2 == 0
			if inv:
				mods[y][x] = not mods[y][x]


## Penalización simplificada (reglas 1, 2 y 4 del estándar): suficiente para elegir una buena máscara.
static func _penalty(size: int, m: Array) -> int:
	var pen := 0
	var dark := 0
	for y in size:
		var run := 1
		for x in size:
			if m[y][x]:
				dark += 1
			if x > 0:
				if m[y][x] == m[y][x - 1]:
					run += 1
				else:
					if run >= 5:
						pen += run - 2
					run = 1
		if run >= 5:
			pen += run - 2
	for x in size:
		var run := 1
		for y in range(1, size):
			if m[y][x] == m[y - 1][x]:
				run += 1
			else:
				if run >= 5:
					pen += run - 2
				run = 1
		if run >= 5:
			pen += run - 2
	for y in size - 1:
		for x in size - 1:
			var c: bool = m[y][x]
			if c == m[y][x + 1] and c == m[y + 1][x] and c == m[y + 1][x + 1]:
				pen += 3
	var total := size * size
	var k := absi(dark * 20 - total * 10) / total
	pen += k * 10
	return pen


static func _gf_mul(x: int, y: int) -> int:
	var z := 0
	for i in range(7, -1, -1):
		z = (z << 1) ^ ((z >> 7) * 0x11D)
		z ^= ((y >> i) & 1) * x
	return z & 0xFF


static func _rs_divisor(degree: int) -> Array[int]:
	var result: Array[int] = []
	result.resize(degree)
	result.fill(0)
	result[degree - 1] = 1
	var root := 1
	for i in degree:
		for j in degree:
			result[j] = _gf_mul(result[j], root)
			if j + 1 < degree:
				result[j] ^= result[j + 1]
		root = _gf_mul(root, 0x02)
	return result


static func _rs_remainder(data: Array[int], div: Array[int]) -> Array[int]:
	var result: Array[int] = []
	result.resize(div.size())
	result.fill(0)
	for b in data:
		var factor: int = b ^ result.pop_front()
		result.append(0)
		for i in div.size():
			result[i] ^= _gf_mul(div[i], factor)
	return result


## Imagen del QR (módulos oscuros sobre blanco, con margen de 4 módulos).
static func image(text: String, px_per_module := 6) -> Image:
	var m := encode(text)
	if m.is_empty():
		return null
	var n := m.size()
	var quiet := 4
	var side := (n + quiet * 2) * px_per_module
	var img := Image.create(side, side, false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	for y in n:
		for x in n:
			if m[y][x]:
				img.fill_rect(Rect2i((x + quiet) * px_per_module, (y + quiet) * px_per_module,
						px_per_module, px_per_module), Color(0.04, 0.06, 0.13))
	return img

extends RefCounted
## Traza un disparo instantáneo (raycast) que puede perforar enemigos y rebotar en paredes.
## Lo usa player.gd en cada perdigón. Sin perforación ni rebotes es un raycast normal.
## Devuelve {"hits": [{collider, position, normal}], "points": [inicio, cada quiebre, final]}.

const MAX_STEPS := 8


static func trace(space: PhysicsDirectSpaceState3D, from: Vector3, dir: Vector3, reach: float,
		exclude: Array[RID], pierce := 0, bounce := 0) -> Dictionary:
	var hits: Array[Dictionary] = []
	var points := PackedVector3Array([from])
	var pos := from
	var d := dir.normalized()
	var left := reach
	var ex: Array[RID] = exclude.duplicate()
	for i in MAX_STEPS:
		if left <= 0.01:
			break
		var query := PhysicsRayQueryParameters3D.create(pos, pos + d * left)
		query.exclude = ex
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			points.append(pos + d * left)
			break
		var col: Object = hit.collider
		hits.append({"collider": col, "position": hit.position, "normal": hit.normal})
		points.append(hit.position)
		left -= pos.distance_to(hit.position)
		var damageable := col != null and col.has_method("hit")
		if damageable and pierce > 0:
			# Atraviesa al enemigo y sigue en línea recta
			pierce -= 1
			ex.append(hit.rid)
			pos = hit.position
		elif not damageable and bounce > 0:
			# Rebota en la pared
			bounce -= 1
			d = d.bounce(hit.normal)
			pos = hit.position + hit.normal * 0.01
		else:
			break
	return {"hits": hits, "points": points}

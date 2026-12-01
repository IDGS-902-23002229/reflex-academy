extends StaticBody3D
## Blanco falso para las pruebas: cuenta cuántas veces lo golpean.

var hits := 0


func hit(_point: Vector3, _damage := 1.0) -> void:
	hits += 1

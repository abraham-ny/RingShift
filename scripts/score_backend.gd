extends RefCounted
## Interface for score storage. LocalScoreBackend is used today; an online
## backend can extend this class later without touching gameplay code.
## submit(board, record) -> {"rank": int (0-based, -1 if not in top list), "is_best": bool}
## fetch(board, limit) -> Array of record Dictionaries, best first.


func submit(_board: String, _record: Dictionary) -> Dictionary:
	push_warning("ScoreBackend.submit not implemented")
	return {"rank": -1, "is_best": false}


func fetch(_board: String, _limit: int = 10) -> Array:
	return []

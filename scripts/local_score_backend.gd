extends "res://scripts/score_backend.gd"
## Stores leaderboards in the local save file via SaveManager.


func submit(board: String, record: Dictionary) -> Dictionary:
	return SaveManager.insert_score(board, record)


func fetch(board: String, limit: int = 10) -> Array:
	var all: Array = SaveManager.get_scores(board)
	if all.size() <= limit:
		return all
	return all.slice(0, limit)

extends Node
## data/recipes/의 레시피를 읽어 둔다. 새 레시피는 .tres 파일 하나만 추가하면 된다.

const RECIPES_DIR: String = "res://data/recipes/"

var _recipes: Array[RecipeData] = []


func _ready() -> void:
	var dir: DirAccess = DirAccess.open(RECIPES_DIR)
	if dir == null:
		return
	for file_name: String in dir.get_files():
		var clean: String = file_name.trim_suffix(".remap")
		if not clean.ends_with(".tres"):
			continue
		var recipe := load(RECIPES_DIR + clean) as RecipeData
		if recipe != null:
			_recipes.append(recipe)


func get_all() -> Array[RecipeData]:
	return _recipes


func get_recipe(id: StringName) -> RecipeData:
	for recipe: RecipeData in _recipes:
		if recipe.id == id:
			return recipe
	return null

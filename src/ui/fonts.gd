extends RefCounted
## Fredoka (SIL OFL) at the weights the game uses.

const _FILE := preload("res://assets/fonts/Fredoka.ttf")
static var _cache := {}


static func weight(w: int) -> FontVariation:
	if not _cache.has(w):
		var f := FontVariation.new()
		f.base_font = _FILE
		f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
		_cache[w] = f
	return _cache[w]


static func bold() -> FontVariation:
	return weight(650)


static func regular() -> FontVariation:
	return weight(450)

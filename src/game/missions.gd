class_name Missions
extends RefCounted
## The errands of the day, in order. Each starts at a door and ends at another; on the way there may
## be a stop first (onto the footbridge). The texts are for the cards and the goal panel.


static func all(map: TownMap) -> Array:
	var s := map.spots
	var bridge_x := map.bridge.centre_x()
	var y := TownMap.SIDEWALK_Y
	return [
		{
			"title": "Brötchen holen",
			"start": "zuhause",
			"lines": "Mama braucht Brötchen.\nDie Bäckerei Krümel ist gleich gegenüber.",
			"rule": "Am Bordstein: links, rechts, links!\nErst wenn alles frei ist, gehen.",
			"goals": [{"pos": s.baeckerei.door, "text": "Zur Bäckerei Krümel"}],
			"done": "Lecker, frische Brötchen!",
		},
		{
			"title": "Ab zum Spielplatz",
			"start": "baeckerei",
			"lines": "Mats wartet am Spielplatz.\nEr ist auf der anderen Seite vom Ahornweg.",
			"rule": "Jede Straße ist neu: wieder links, rechts, links!",
			"goals": [{"pos": s.spielplatz.door, "text": "Zum Spielplatz"}],
			"done": "Mats freut sich!",
		},
		{
			"title": "Bonbons kaufen",
			"start": "spielplatz",
			"lines": "Der Bonbon-Laden ist hinter der Hauptstraße.\nDa fahren ganz viele schnelle Autos.",
			"rule": "Über die Hauptstraße geht man NIE zu Fuß.\nNimm die Brücke!",
			"goals": [
				{"pos": Vector3(bridge_x, y, TownMap.FootBridge.SOUTH + 1.0), "text": "Zur Brücke", "bridge": true},
				{"pos": s.bonbons.door, "text": "Zum Bonbon-Laden"},
			],
			"done": "Eine ganze Tüte Bonbons!",
		},
		{
			"title": "Nach Hause",
			"start": "bonbons",
			"lines": "Brötchen und Bonbons sind da.\nJetzt geht es nach Hause.",
			"rule": "Wieder über die Brücke.\nUnd an jeder Straße: links, rechts, links!",
			"goals": [
				{"pos": Vector3(bridge_x, y, TownMap.FootBridge.NORTH - 1.0), "text": "Zur Brücke", "bridge": true},
				{"pos": s.zuhause.door, "text": "Nach Hause"},
			],
			"done": "Zuhause!",
		},
	]

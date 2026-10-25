class_name Missions
extends RefCounted
## The errands of the day, in order. Each starts at a door and ends at another; on the way there may
## be a stop first (onto the footbridge, to a crossing, to the ball). The texts are for the cards and
## the goal panel. "ball": Mats kicks his ball onto the street when the errand starts. "ausparken":
## Paul's dad backs his car out of the driveway when the child comes along. "raser": the way (+1
## east, -1 west) a car comes that runs the red at the pedestrian light. A goal with "ducks" feeds
## the ducks on the pond. "abbieger": the side street a car turns into, at the corner the child
## crosses it. "spielstrasse": cars drive through the Spielstraße while the child plays there; a goal
## with "bubbles" is done once the child has caught that many of Emma's bubbles and the cars are
## through.


static func all(map: TownMap) -> Array:
	var s := map.spots
	var bridge_x := map.bridge.centre_x()
	var y := TownMap.SIDEWALK_Y
	var zebra_x: float = TownMap.CROSSINGS[0].x
	var ampel_x: float = TownMap.CROSSINGS[1].x
	var north_kerb := TownMap.SCHUL_Z - TownMap.SCHUL_W * 0.5 - 0.7
	var south_kerb := TownMap.SCHUL_Z + TownMap.SCHUL_W * 0.5 + 0.7
	var emma := map.emma + map.play_street.axis() * 1.7  # in front of her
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
			"title": "Ball spielen",
			"start": "spielplatz",
			"lines": "Mats will mit dir Ball spielen.\nAber Mats schießt ganz schön doll ...",
			"rule": "Ball auf der Straße? Stehen bleiben!\nErst links, rechts, links. Dann holen.",
			"ball": true,
			"goals": [
				{"pos": Ball.REST, "text": "Hol den Ball", "ball": true},
				{"pos": s.spielplatz.door, "text": "Zurück zu Mats"},
			],
			"done": "Danke! Jetzt spielt Mats lieber im Sandkasten.",
		},
		{
			"title": "Seifenblasen",
			"start": "spielplatz",
			"lines": "Emma macht Seifenblasen, gleich um die Ecke in der Spielstraße.\nDa darfst du auf der Straße spielen!",
			"rule": "In der Spielstraße darfst du spielen.\nKommt ein Auto: an den Rand und warten!",
			"spielstrasse": true,
			"goals": [
				{"pos": emma, "text": "Zu Emma in die Spielstraße"},
				{"pos": emma, "text": "Fang 8 Seifenblasen", "bubbles": 8},
				{"pos": s.spielplatz.door, "text": "Zurück zu Mats"},
			],
			"done": "So viele Seifenblasen! Emma winkt dir nach.",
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
			"done": "Zuhause! Erst Mittagessen, dann geht es weiter.",
		},
		{
			"title": "Zu Paul",
			"start": "zuhause",
			"lines": "Paul hat Geburtstag! Bring ihm sein Geschenk.\nEr wohnt unten in der Gartenstraße.",
			"rule": "Weißes Licht am Auto? Stehen bleiben!\nWarte, bis es weggefahren ist.",
			"ausparken": true,
			"goals": [{"pos": s.paul.door, "text": "Zu Paul"}],
			"done": "Paul freut sich riesig über das Geschenk!",
		},
		{
			"title": "Kerzen holen",
			"start": "paul",
			"lines": "Pauls Mama hat keine Kerzen für den Kuchen!\nHol welche am Kiosk, Ecke Spielplatzweg.",
			"rule": "An der Ecke biegen Autos ab!\nBlinkt eins, warte, bis es vorbei ist.",
			"abbieger": "Spielplatzweg",
			"goals": [
				{"pos": s.kiosk.door, "text": "Zum Kiosk"},
				{"pos": s.paul.door, "text": "Zurück zu Paul"},
			],
			"done": "Acht Kerzen! Paul pustet alle auf einmal aus.",
		},
		{
			"title": "Eis essen",
			"start": "paul",
			"lines": "Oma hat dir Geld für ein Eis gegeben.\nDie Eisdiele ist auf der anderen Seite der Schulstraße.",
			"rule": "Über die Schulstraße nur am Zebrastreifen.\nWarte, bis die Autos stehen!",
			"goals": [
				{"pos": Vector3(zebra_x, y, north_kerb), "text": "Zum Zebrastreifen"},
				{"pos": s.eisdiele.door, "text": "Zur Eisdiele"},
			],
			"done": "Mmh, Schoko und Erdbeere!",
		},
		{
			"title": "Zu Oma",
			"start": "eisdiele",
			"lines": "Oma wohnt wieder drüben, auf der anderen Seite.\nWeiter vorne ist eine Ampel.",
			"rule": "Bei Rot: stehen bleiben.\nErst bei Grün gehen!",
			"goals": [
				{"pos": Vector3(ampel_x, y, south_kerb), "text": "Zur Ampel"},
				{"pos": s.oma.door, "text": "Zu Oma"},
			],
			"done": "Oma hat Kuchen gebacken!",
		},
		{
			"title": "Zur Schule",
			"start": "oma",
			"lines": "Lena hat ihren Turnbeutel bei Oma vergessen.\nBring ihn zur Schule, gleich drüben an der Ampel.",
			"rule": "Auch bei Grün: erst gucken!\nGeh erst, wenn alle Autos stehen.",
			"raser": -1,
			"goals": [
				{"pos": Vector3(ampel_x, y, north_kerb), "text": "Zur Ampel"},
				{"pos": s.schule.door, "text": "Zur Schule"},
			],
			"done": "Lena freut sich: Jetzt kann sie mitturnen!",
		},
		{
			"title": "Enten füttern",
			"start": "schule",
			"lines": "Hinter der Schule ist der Stadtpark mit dem Ententeich.\nOma hat dir altes Brot für die Enten mitgegeben.",
			"rule": "Am Radweg auch: links, rechts, links!\nFahrräder sind leise und schnell.",
			"goals": [
				{"pos": s.park.door, "text": "Zum Stadtpark"},
				{"pos": s.teich.door, "text": "Zum Ententeich", "ducks": true},
			],
			"done": "Quak, quak! Die Enten freuen sich.",
		},
		{
			"title": "Ab nach Hause",
			"start": "teich",
			"lines": "Oma hat dir einen Brief für den Briefkasten mitgegeben.\nAm Birkenweg parken viele Autos.",
			"rule": "Parkende Autos? Erst vor bis zur Kante.\nDann links, rechts, links!",
			"goals": [
				{"pos": s.park.door, "text": "Raus aus dem Park"},
				{"pos": Vector3(ampel_x, y, south_kerb), "text": "Zur Ampel"},
				{"pos": s.briefkasten.door, "text": "Zum Briefkasten"},
				{"pos": s.zuhause.door, "text": "Nach Hause"},
			],
			"done": "Zuhause!",
		},
	]

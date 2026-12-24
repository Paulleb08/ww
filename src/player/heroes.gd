class_name Heroes
## Les trois personnages jouables : identité, allure, domicile, voiture, habitudes.
## "home" et "haunts" : [ville, position locale] ; un héros laissé seul assez longtemps est
## retrouvé dans l'une de ses habitudes, avec la réplique correspondante.

const LIST: Array[Dictionary] = [
	{
		"name": "Moussa", "full": "Moussa Diarra", "from": "Cité des Tilleuls, Seine-Saint-Denis", "color": Color(0.35, 0.68, 0.95), "weapon": 1,
		"home": [CityData.SAINT_DENIS, Vector2(3440.0, 1000.0)], "car": {"kind": &"berline", "paint": Color(0.42, 0.44, 0.47)},
		"look": {"model": "moussa", "hair_color": Color(0.03, 0.026, 0.024), "beard": 0.55, "shaved": 0.9, "tint": {"elvs_hooded_sweat_jacket1": Color(0.17, 0.18, 0.2), "cortu_cargo_pants": Color(0.02, 0.022, 0.028)}},
		"haunts": [
			[CityData.SAINT_DENIS, Vector2(3400.0, 1060.0), "Bon, l'entraînement des petits est fini. On bouge."],
			[CityData.SAINT_DENIS, Vector2(3466.0, 1492.0), "Awa m'a demandé du pain et du lait. Ça attendra dix minutes."],
			[CityData.PARIS, Vector2(4607.0, 300.0), "Barbès un samedi. Plus de monde qu'au Stade de France."],
		],
	},
	{
		"name": "Yanis", "full": "Yanis Belkacem", "from": "Cité des Cigales, Marseille", "color": Color(0.95, 0.62, 0.2), "weapon": 2,
		"home": [CityData.MARSEILLE_NORD, Vector2(2547.0, 1845.0)], "car": {"kind": &"citadine", "paint": Color(0.75, 0.75, 0.73)},
		"look": {"model": "yanis", "skin_tone": Color(0.95, 0.87, 0.8), "hair_color": Color(0.045, 0.034, 0.028), "beard": 0.7, "shaved": 0.8, "tint": {"namuhekam_male_polo_shirt": Color(0.03, 0.12, 0.11), "punkduck_male_classic_jeans": Color(0.1, 0.15, 0.26)}},
		"haunts": [
			[CityData.MARSEILLE_NORD, Vector2(2521.0, 1665.0), "Oui maman, je mange. Je te rappelle."],
			[CityData.MARSEILLE, Vector2(2203.0, 2406.0), "Un café sur la Canebière, et déjà trois personnes qui veulent me vendre une montre."],
			[CityData.MARSEILLE, Vector2(1600.0, 2350.0), "Le port, le soir. On oublierait presque les factures."],
		],
	},
	{
		"name": "Loïc", "full": "Loïc Kerjean", "from": "Lotissement des Ajoncs, Orvault", "color": Color(0.45, 0.82, 0.42), "weapon": 3,
		"home": [CityData.NANTES_NORD, Vector2(470.0, 1480.0)], "car": {"kind": &"utilitaire", "paint": Color(0.85, 0.85, 0.83)},
		"look": {"model": "loic", "hair_color": Color(0.2, 0.13, 0.08), "beard": 0.9, "shaved": 0.5},
		"haunts": [
			[CityData.NANTES_NORD, Vector2(560.0, 1470.0), "La haie est taillée, le voisin est content. Passons aux choses sérieuses."],
			[CityData.NANTES, Vector2(950.0, 2050.0), "Deux heures de soudure pour Erwan, et il me paie en galettes."],
			[CityData.NANTES, Vector2(1857.0, 1400.0), "La Loire monte. Mon père disait qu'elle finit toujours par redescendre."],
		],
	},
]

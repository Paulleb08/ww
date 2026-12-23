class_name Heroes
## Les trois personnages jouables : identité, allure, domicile, voiture, habitudes.
## "home" et "haunts" : [ville, position locale] ; un héros laissé seul assez longtemps est
## retrouvé dans l'une de ses habitudes, avec la réplique correspondante.

const LIST: Array[Dictionary] = [
	{
		"name": "Moussa", "full": "Moussa Diarra", "from": "Cité des Tilleuls, Seine-Saint-Denis", "color": Color(0.35, 0.68, 0.95), "weapon": 1,
		"home": [CityData.SAINT_DENIS, Vector2(440.0, 480.0)], "car": {"kind": &"berline", "paint": Color(0.42, 0.44, 0.47)},
		"look": {"face": 1, "hair": "degrade", "top": "capuche", "top_color": Color(0.16, 0.2, 0.28), "leg_color": Color(0.05, 0.055, 0.065),
			"shoe_color": Color(0.6, 0.6, 0.58), "skin": Color(0.3, 0.2, 0.145), "hair_color": Color(0.02, 0.017, 0.015), "beard": 0.45},
		"haunts": [
			[CityData.SAINT_DENIS, Vector2(330.0, 480.0), "Bon, l'entraînement des petits est fini. On bouge."],
			[CityData.SAINT_DENIS, Vector2(480.0, 840.0), "Awa m'a demandé du pain et du lait. Ça attendra dix minutes."],
			[CityData.PARIS, Vector2(700.0, 387.0), "Barbès un samedi. Plus de monde qu'au Stade de France."],
		],
	},
	{
		"name": "Yanis", "full": "Yanis Belkacem", "from": "Cité des Cigales, Marseille", "color": Color(0.95, 0.62, 0.2), "weapon": 2,
		"home": [CityData.MARSEILLE_NORD, Vector2(530.0, 480.0)], "car": {"kind": &"citadine", "paint": Color(0.75, 0.75, 0.73)},
		"look": {"face": 2, "hair": "boucle", "top": "blouson", "leather": false, "under": Color(0.7, 0.7, 0.68), "top_color": Color(0.42, 0.45, 0.46), "leg_color": Color(0.13, 0.18, 0.28),
			"shoe_color": Color(0.05, 0.05, 0.055), "skin": Color(0.66, 0.49, 0.37), "hair_color": Color(0.035, 0.024, 0.018), "beard": 0.6},
		"haunts": [
			[CityData.MARSEILLE_NORD, Vector2(440.0, 570.0), "Oui maman, je mange. Je te rappelle."],
			[CityData.MARSEILLE, Vector2(600.0, 297.5), "Un café sur la Canebière, et déjà trois personnes qui veulent me vendre une montre."],
			[CityData.MARSEILLE, Vector2(420.0, 407.5), "Le port, le soir. On oublierait presque les factures."],
		],
	},
	{
		"name": "Loïc", "full": "Loïc Kerjean", "from": "Lotissement des Ajoncs, Orvault", "color": Color(0.45, 0.82, 0.42), "weapon": 3,
		"home": [CityData.NANTES_NORD, Vector2(260.0, 400.0)], "car": {"kind": &"utilitaire", "paint": Color(0.85, 0.85, 0.83)},
		"look": {"face": 0, "hair": "court", "top": "blouson", "leather": true, "under": Color(0.3, 0.32, 0.36), "top_color": Color(0.12, 0.09, 0.07), "leg_color": Color(0.13, 0.19, 0.3),
			"shoe_color": Color(0.09, 0.055, 0.03), "skin": Color(0.8, 0.62, 0.5), "hair_color": Color(0.05, 0.033, 0.02), "beard": 0.8},
		"haunts": [
			[CityData.NANTES_NORD, Vector2(350.0, 390.0), "La haie est taillée, le voisin est content. Passons aux choses sérieuses."],
			[CityData.NANTES, Vector2(500.0, 660.0), "Deux heures de soudure pour Erwan, et il me paie en galettes."],
			[CityData.NANTES, Vector2(650.0, 520.0), "La Loire monte. Mon père disait qu'elle finit toujours par redescendre."],
		],
	},
]

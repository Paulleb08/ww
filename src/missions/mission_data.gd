class_name MissionData
## Histoire de Loïc Kerjean (13 missions, de Nantes à Paris) et boulots annexes générés.
##
## Une mission : {title, contact, city, start (local), reward, steps, sms (message reçu après)}.
## Une étape : {do, text, ...} ; positions en coordonnées locales de la ville de la mission
## (ou de la ville "in"), recalées sur l'axe de la rue est-ouest la plus proche.
##   talk    : say = [[qui, réplique], ...]
##   car     : at, paint — monter dans la voiture de mission
##   goto    : at — s'y rendre (à pied ou en voiture)
##   deliver : at — y amener la voiture de mission (ou n'importe laquelle s'il n'y en a pas)
##   kill    : at, count — éliminer les truands armés
##   destroy : at, speed — détruire la voiture d'un fuyard (ou la lui prendre)
##   race    : points — passer les points de contrôle en voiture
##   lose    : stars — semer la police (avis forcé à `stars` étoiles si > 0)
##   survive : stars, time — tenir jusqu'à la fin du chrono
## "time" sur n'importe quelle étape : limite au-delà de laquelle la mission échoue (sauf survive).

const CONTACTS: Array[Dictionary] = [
	{"name": "Erwan", "idle": "Tranquille, cousin. Passe à l'atelier quand tu veux."},
	{"name": "Sandrine Lafitte", "idle": "Je n'ai rien pour vous aujourd'hui. Buvez un verre de Pessac à ma santé."},
	{"name": "Karim Benali", "idle": "Wesh Loïc ! Rien de neuf sur le port, frère."},
	{"name": "Commissaire Delorme", "idle": "Ne m'appelez pas sur cette ligne, Kerjean."},
	{"name": "Maman", "idle": "Tu manges bien, au moins ? Ton père serait fier... enfin, je crois."},
]


static func story() -> Array[Dictionary]:
	return [
		{
			"title": "Retour au pays", "contact": 0, "city": 0, "start": Vector2(300.0, 660.0), "reward": 300,
			"steps": [
				{"do": "talk", "say": [["Erwan", "Loïc ! Six ans aux chantiers de Saint-Nazaire et tu débarques sans prévenir ?"],
					["Loïc", "J'ai besoin de bosser, Erwan. N'importe quoi."],
					["Erwan", "Ma caisse est garée près du château des ducs. Ramène-la à l'atelier, et vite."]]},
				{"do": "car", "at": Vector2(620.0, 450.0), "paint": Color(0.42, 0.44, 0.47), "text": "Récupère la voiture d'Erwan près du château des ducs."},
				{"do": "deliver", "at": Vector2(500.0, 730.0), "time": 120.0, "text": "Ramène la voiture à l'atelier, sur l'Île de Nantes."},
			],
			"sms": "Erwan : t'es pas rouillé. Repasse à l'atelier, j'ai un souci avec les Morvan.",
		},
		{
			"title": "Dettes de jeu", "contact": 0, "city": 0, "start": Vector2(420.0, 730.0), "reward": 800,
			"steps": [
				{"do": "talk", "say": [["Erwan", "Les frères Morvan me réclament cinq mille balles pour une partie de poker truquée."],
					["Loïc", "Et tu veux que je leur parle."], ["Erwan", "Parle fort. Ils traînent au nord, vers Saint-Félix."]]},
				{"do": "goto", "at": Vector2(200.0, 100.0), "text": "Va voir les frères Morvan au nord de la ville."},
				{"do": "kill", "at": Vector2(200.0, 100.0), "count": 3, "text": "Élimine les frères Morvan."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Erwan : merci cousin. J'ai une livraison pour toi, passe me voir sur le quai.",
		},
		{
			"title": "Livraison express", "contact": 0, "city": 0, "start": Vector2(100.0, 450.0), "reward": 600,
			"steps": [
				{"do": "talk", "say": [["Erwan", "Trois cents caisses de muscadet, sans étiquette. Le client attend à Rezé."],
					["Loïc", "Sans étiquette, hein ?"], ["Erwan", "Il ferme dans une minute. Roule."]]},
				{"do": "car", "at": Vector2(300.0, 660.0), "paint": Color(0.85, 0.85, 0.83), "text": "Monte dans la voiture chargée devant le Hangar à bananes."},
				{"do": "deliver", "at": Vector2(500.0, 940.0), "time": 75.0, "text": "Livre la marchandise à Rezé, de l'autre côté du bras de Pirmil."},
			],
			"sms": "Sandrine Lafitte : Erwan m'a parlé de vous. J'ai une voiture à faire descendre à Bordeaux. Elle vous attend près de la cathédrale de Nantes.",
		},
		{
			"title": "La route des vins", "contact": 1, "city": 0, "start": Vector2(600.0, 240.0), "reward": 1500,
			"steps": [
				{"do": "talk", "say": [["Sandrine", "Monsieur Kerjean. La berline noire près de la cathédrale est à moi."],
					["Sandrine", "Je la veux devant la place de la Bourse, à Bordeaux. Sans une rayure."], ["Loïc", "Par l'A83. Compris."]]},
				{"do": "car", "at": Vector2(420.0, 240.0), "paint": Color(0.06, 0.06, 0.07), "text": "Monte dans la berline de Sandrine."},
				{"do": "deliver", "in": 2, "at": Vector2(580.0, 549.5), "text": "Conduis la berline à Bordeaux, place de la Bourse (A83)."},
			],
			"sms": "Sandrine Lafitte : parfait. Passez me voir près de la cathédrale Saint-André.",
		},
		{
			"title": "Grand cru", "contact": 1, "city": 2, "start": Vector2(250.0, 580.0), "reward": 1200,
			"steps": [
				{"do": "talk", "say": [["Sandrine", "On m'a volé quarante caisses de Margaux. Les voleurs roulent dans les Chartrons."],
					["Sandrine", "Je ne veux plus jamais les revoir. Ni eux, ni leur voiture."]]},
				{"do": "destroy", "at": Vector2(500.0, 160.0), "speed": 17.0, "text": "Détruis la voiture des voleurs."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Sandrine Lafitte : les Girard ont pris un de mes entrepôts. Venez à la Grosse Cloche.",
		},
		{
			"title": "Les Chartrons", "contact": 1, "city": 2, "start": Vector2(520.0, 880.0), "reward": 1800,
			"steps": [
				{"do": "talk", "say": [["Sandrine", "Les Girard occupent mon entrepôt des Chartrons. Cinq hommes, armés."],
					["Loïc", "Ça fait beaucoup pour du vin."], ["Sandrine", "Ça fait beaucoup d'argent, Monsieur Kerjean."]]},
				{"do": "goto", "at": Vector2(500.0, 160.0), "text": "Rends-toi aux entrepôts des Chartrons."},
				{"do": "kill", "at": Vector2(500.0, 160.0), "count": 5, "text": "Chasse les Girard de l'entrepôt."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Sandrine Lafitte : mon neveu organise une course sur les quais ce soir. Montrez-lui.",
		},
		{
			"title": "Course sur les quais", "contact": 1, "city": 2, "start": Vector2(400.0, 290.0), "reward": 1000,
			"steps": [
				{"do": "talk", "say": [["Sandrine", "Mon neveu se croit pilote. Six points de contrôle, deux minutes et demie."],
					["Loïc", "Et si je gagne ?"], ["Sandrine", "Marseille vous attend. Un ami à moi a besoin d'un chauffeur."]]},
				{"do": "car", "at": Vector2(300.0, 290.0), "paint": Color(0.75, 0.08, 0.06), "text": "Monte dans la voiture de course."},
				{"do": "race", "time": 150.0, "text": "Passe tous les points de contrôle.",
					"points": [Vector2(400.0, 94.0), Vector2(700.0, 224.0), Vector2(600.0, 744.0), Vector2(400.0, 744.0), Vector2(150.0, 420.0), Vector2(300.0, 290.0)]},
			],
			"sms": "Karim Benali : Sandrine dit que tu conduis comme un fou. Descends à Marseille, sur la Canebière.",
		},
		{
			"title": "Bienvenue à Marseille", "contact": 2, "city": 3, "start": Vector2(600.0, 352.5), "reward": 2000,
			"steps": [
				{"do": "talk", "say": [["Karim", "Alors c'est toi le Breton ? Ici c'est pas la Loire, frère."],
					["Karim", "Une équipe rackette mes bars au Panier. Va leur dire bonjour."]]},
				{"do": "goto", "at": Vector2(350.0, 77.5), "text": "Monte au Panier, derrière la Major."},
				{"do": "kill", "at": Vector2(350.0, 77.5), "count": 4, "text": "Élimine les racketteurs."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Karim Benali : un indic s'apprête à parler. Rejoins-moi devant le Vélodrome.",
		},
		{
			"title": "Le Vieux-Port", "contact": 2, "city": 3, "start": Vector2(700.0, 462.5), "reward": 2200,
			"steps": [
				{"do": "talk", "say": [["Karim", "Le Gros Marcel file à l'Évêché balancer tout le monde."],
					["Karim", "Il roule vers le centre. S'il arrive, on est tous cuits."]]},
				{"do": "destroy", "at": Vector2(850.0, 77.5), "speed": 19.0, "text": "Arrête la voiture du Gros Marcel."},
			],
			"sms": "Karim Benali : une voiture pleine à craquer doit quitter le port. Passe à la corniche.",
		},
		{
			"title": "Les calanques", "contact": 2, "city": 3, "start": Vector2(450.0, 517.5), "reward": 3000,
			"steps": [
				{"do": "talk", "say": [["Karim", "Le coffre est plein. La BAC surveille le port, elle va te tomber dessus."],
					["Karim", "Sème-la, puis dépose la voiture dans les quartiers nord."]]},
				{"do": "car", "at": Vector2(400.0, 297.5), "paint": Color(0.1, 0.25, 0.18), "text": "Monte dans la voiture sur le quai du Vieux-Port."},
				{"do": "lose", "stars": 3, "text": "La BAC t'a repéré. Sème-la."},
				{"do": "deliver", "at": Vector2(850.0, 77.5), "text": "Dépose la voiture dans les quartiers nord."},
			],
			"sms": "Commissaire Delorme : Kerjean. Je sais tout de Nantes, Bordeaux et Marseille. Paris, place de l'Étoile. Demain.",
		},
		{
			"title": "Le périph'", "contact": 3, "city": 1, "start": Vector2(350.0, 472.0), "reward": 2500,
			"steps": [
				{"do": "talk", "say": [["Delorme", "Vous travaillez pour moi, maintenant. Ou pour l'administration pénitentiaire."],
					["Delorme", "Un go-fast vient de passer la porte Maillot. Je ne veux pas de procès."]]},
				{"do": "destroy", "at": Vector2(650.0, 387.0), "speed": 22.0, "text": "Détruis le go-fast."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Commissaire Delorme : la BRI me soupçonne. Venez à Montparnasse, j'ai besoin d'une diversion.",
		},
		{
			"title": "Flic ripou", "contact": 3, "city": 1, "start": Vector2(650.0, 1237.0), "reward": 4000,
			"steps": [
				{"do": "talk", "say": [["Delorme", "La BRI fouille mon bureau. Occupez-les pendant que je fais le ménage."],
					["Loïc", "Vous voulez que je me fasse tirer dessus par la police ?"], ["Delorme", "Par la meilleure police de France, Kerjean."]]},
				{"do": "survive", "stars": 4, "time": 90.0, "text": "Survis à la BRI."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Erwan : Loïc, Delorme veut te faire porter le chapeau pour tout. Il se planque à Montmartre.",
		},
		{
			"title": "Montmartre", "contact": 0, "city": 1, "start": Vector2(1300.0, 472.0), "reward": 10000,
			"steps": [
				{"do": "talk", "say": [["Loïc", "Delorme s'est servi de moi d'un bout à l'autre du pays."],
					["Loïc", "Ça se termine sur la butte. Ce soir."]]},
				{"do": "goto", "at": Vector2(650.0, 217.0), "text": "Monte à Montmartre."},
				{"do": "kill", "at": Vector2(650.0, 217.0), "count": 6, "text": "Élimine Delorme et sa garde rapprochée."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Maman : mon grand, j'ai vu Paris aux infos. Rentre à la maison, il y a du far breton.",
		},
	]


const SIDE_JOBS: Array[String] = ["Course de rue", "Livraison", "Contrat"]


## Boulot annexe dans `city` : 0 course, 1 livraison, 2 contrat. Points tirés sur des carrefours
## praticables ; `from` = position locale du joueur.
static func side_job(kind: int, city: CityGenerator, from: Vector2, rng: RandomNumberGenerator) -> Dictionary:
	match kind:
		0:
			var pts: Array = []
			var last := from
			for i: int in 5:
				last = _road_point(city, last, 150.0, 350.0, rng)
				pts.append(last)
			return {"title": SIDE_JOBS[0], "reward": 700, "steps": [
				{"do": "race", "time": 40.0 + _length(from, pts) / 12.0, "points": pts, "text": "Course : passe les points de contrôle en voiture."}]}
		1:
			var a := _road_point(city, from, 100.0, 250.0, rng)
			var b := _road_point(city, a, 400.0, 900.0, rng)
			return {"title": SIDE_JOBS[1], "reward": 500, "steps": [
				{"do": "goto", "at": a, "text": "Récupère le colis."},
				{"do": "deliver", "at": b, "time": 30.0 + a.distance_to(b) / 10.0, "text": "Livre le colis avant la fin du chrono."}]}
		_:
			var c := _road_point(city, from, 200.0, 500.0, rng)
			return {"title": SIDE_JOBS[2], "reward": 1000, "steps": [
				{"do": "goto", "at": c, "text": "Rejoins la cible."},
				{"do": "kill", "at": c, "count": 3, "text": "Élimine la cible et ses gardes du corps."},
				{"do": "lose", "text": "Sème la police."}]}


## Carrefour praticable (au moins un tronçon carrossable) à une distance comprise entre min_d et max_d.
static func _road_point(city: CityGenerator, from: Vector2, min_d: float, max_d: float, rng: RandomNumberGenerator) -> Vector2:
	var fallback := Vector2.INF
	for attempt: int in 60:
		var n := Vector2i(rng.randi_range(0, city.blocks), rng.randi_range(0, city.blocks))
		var drivable := false
		for d: Vector2i in CityGenerator.DIRS:
			drivable = drivable or city.can_drive(n, n + d)
		if not drivable:
			continue
		var p := city.node_point(n)
		var dist := p.distance_to(from)
		if dist >= min_d and dist <= max_d:
			return p
		if fallback == Vector2.INF or absf(dist - min_d) < absf(fallback.distance_to(from) - min_d):
			fallback = p
	return fallback


static func _length(from: Vector2, pts: Array) -> float:
	var total := 0.0
	var last := from
	for p: Vector2 in pts:
		total += last.distance_to(p)
		last = p
	return total

class_name CityData
## Les cinq villes (0-4) et leurs banlieues (5-9). Le terrain lui-même (rues, bâtiments, eau, monuments) vient de
## assets/cities/<id>.bin ; ici, leur place dans le monde et ce qui est propre au jeu.
## Coordonnées locales en mètres réels depuis le coin nord-ouest de la carte (x vers l'est, z vers le sud).
## "sign", "slogan" : panneau d'entrée de ville ; "boards" : panneaux de quartier [lieu, nom] ; "spawn" : retour après un séjour à l'hôpital ou au commissariat.

enum { NANTES, PARIS, BORDEAUX, MARSEILLE, LYON, NANTES_NORD, SAINT_DENIS, MERIGNAC, MARSEILLE_NORD, LYON_EST }


static func profiles() -> Array[Dictionary]:
	return [
		{"id": &"nantes", "name": "Nantes", "sign": "NANTES / NAONED", "slogan": "Éléphant en liberté", "origin": Vector2(-8700.0, -2600.0), "spawn": Vector2(950.0, 2050.0)},
		{"id": &"paris", "name": "Paris", "sign": "PARIS", "slogan": "Stationnement : 48 € de l'heure", "origin": Vector2(-2500.0, -7400.0), "spawn": Vector2(3310.0, 1996.0), "shutters": false},
		{"id": &"bordeaux", "name": "Bordeaux", "sign": "BORDEAUX", "slogan": "Ici on dit chocolatine", "origin": Vector2(-6500.0, 3400.0), "spawn": Vector2(716.0, 2493.0)},
		{"id": &"marseille", "name": "Marseille", "sign": "MARSEILLE", "slogan": "C'est pas la France, c'est mieux", "origin": Vector2(5000.0, 6000.0), "spawn": Vector2(1788.0, 2463.0)},
		{"id": &"lyon", "name": "Lyon", "sign": "LYON", "slogan": "Capitale autoproclamée du bouchon", "origin": Vector2(4600.0, -2600.0), "spawn": Vector2(1169.0, 1794.0)},
		{"id": &"nantes_nord", "name": "Nantes Nord", "sign": "ORVAULT / ORVEZ", "slogan": "Ici on ne klaxonne pas", "origin": Vector2(-8900.0, -5600.0), "spawn": Vector2(500.0, 1500.0),
			"boards": [[Vector2(500.0, 1500.0), "Lotissement des Ajoncs"]]},
		{"id": &"saint_denis", "name": "Seine-Saint-Denis", "sign": "SAINT-DENIS", "slogan": "Travaux livrés hier (2041)", "origin": Vector2(2300.0, -10600.0), "spawn": Vector2(3415.0, 1042.0),
			"boards": [[Vector2(3415.0, 1042.0), "Cité des Tilleuls"]]},
		{"id": &"merignac", "name": "Bordeaux Ouest", "sign": "MÉRIGNAC", "slogan": "Zone commerciale avec mairie", "origin": Vector2(-9600.0, 3600.0), "spawn": Vector2(1221.0, 656.0)},
		{"id": &"marseille_nord", "name": "Quartiers Nord", "sign": "MARSEILLE 15e", "slogan": "La mairie, c'est loin", "origin": Vector2(3600.0, 3000.0), "spawn": Vector2(2557.0, 1850.0),
			"boards": [[Vector2(2557.0, 1850.0), "Cité des Cigales"]]},
		{"id": &"lyon_est", "name": "Lyon Est", "sign": "VAULX-EN-VELIN", "slogan": "Le métro arrive. En 2035.", "origin": Vector2(8300.0, -1900.0), "spawn": Vector2(1436.0, 1381.0),
			"boards": [[Vector2(1436.0, 1381.0), "Cité du Mas"]]},
	]

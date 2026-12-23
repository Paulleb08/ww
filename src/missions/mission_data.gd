class_name MissionData
## Histoire de Moussa, Yanis et Loïc (cinq actes) et boulots annexes générés.
## Valmont Développement veut raser la cité des Tilleuls, celle des Cigales et le lotissement des Ajoncs.
##
## Une mission : {act, hero, title, contact, city, start (local), reward, steps, sms (message reçu après)}.
## "hero" : celui qui peut la lancer ; TRIO = mission commune, lancée par n'importe lequel des trois.
## Un acte s'ouvre quand toutes les missions du précédent sont finies.
## Une étape : {do, text, ...} ; positions en coordonnées locales de la ville de la mission
## (ou de la ville "in"), recalées sur l'axe de la rue est-ouest la plus proche.
##   talk    : say = [[qui, réplique], ...]
##   car     : at, paint, kind — monter dans la voiture de mission
##   goto    : at — s'y rendre (à pied ou en voiture)
##   deliver : at — y amener la voiture de mission (ou n'importe laquelle s'il n'y en a pas)
##   kill    : at, count — éliminer les hommes armés
##   destroy : at, speed — détruire la voiture d'un fuyard (ou la lui prendre)
##   race    : points — passer les points de contrôle en voiture
##   lose    : stars — semer la police (avis forcé à `stars` étoiles si > 0)
##   survive : stars, time — tenir jusqu'à la fin du chrono
##   switch  : hero, at — passer aux commandes d'un autre héros, posté en `at`
## "time" sur n'importe quelle étape : limite au-delà de laquelle la mission échoue (sauf survive).

const TRIO: int = -1

const CONTACTS: Array[Dictionary] = [
	{"name": "Awa Diarra", "idle": "Je suis au local de l'association. Passe quand tu veux, il y a du thé."},
	{"name": "Karim Benali", "idle": "Rien de neuf au garage. Fais attention à toi."},
	{"name": "Erwan", "idle": "Tranquille. Passe à l'atelier quand tu veux."},
	{"name": "Sandrine Lafitte", "idle": "Je n'ai rien pour vous aujourd'hui. Buvez un verre de Pessac à ma santé."},
	{"name": "Commissaire Delorme", "idle": "N'appelez plus jamais sur cette ligne."},
	{"name": "Maman", "idle": "Tu manges bien, au moins ? Et couvre-toi, il fait frais."},
	{"name": "Inès Vautrin", "idle": "Je recoupe mes sources. Gardez votre téléphone allumé."},
]


static func story() -> Array[Dictionary]:
	return [
		# --- Acte I : chacun chez soi. Moussa, Seine-Saint-Denis ---
		{
			"act": 1, "hero": 0, "title": "Les Tilleuls", "contact": 0, "city": CityData.SAINT_DENIS, "start": Vector2(330.0, 480.0), "reward": 300,
			"steps": [
				{"do": "talk", "say": [["Awa", "Moussa ! La camionnette de l'épicerie solidaire a disparu cette nuit. Avec cent cinquante colis dedans."],
					["Moussa", "Trois ans que je fais les nuits en camion pour souffler un peu ici, et voilà."],
					["Awa", "Les petits l'ont vue garée plus au nord. Ramène-la avant la distribution."]]},
				{"do": "car", "at": Vector2(420.0, 299.0), "kind": &"utilitaire", "paint": Color(0.85, 0.85, 0.83), "text": "Récupère la camionnette de l'association, au nord de la cité."},
				{"do": "deliver", "at": Vector2(560.0, 480.0), "time": 120.0, "text": "Ramène les colis au pied des Tilleuls."},
			],
			"sms": "Awa Diarra : tout le monde a eu son colis. Mais des types sont passés réclamer un « loyer » à l'association. Reviens au local.",
		},
		{
			"act": 1, "hero": 0, "title": "Loyer de la peur", "contact": 0, "city": CityData.SAINT_DENIS, "start": Vector2(560.0, 569.0), "reward": 800,
			"steps": [
				{"do": "talk", "say": [["Awa", "Ils veulent huit cents euros par mois pour nous laisser distribuer des pâtes."],
					["Moussa", "Et l'office HLM ?"],
					["Awa", "L'office dit que l'immeuble est vendu. À qui ? Ils ne savent pas."],
					["Moussa", "Je vais demander aux encaisseurs. Poliment d'abord."]]},
				{"do": "goto", "at": Vector2(200.0, 120.0), "text": "Trouve les racketteurs, du côté de Stains."},
				{"do": "kill", "at": Vector2(200.0, 120.0), "count": 3, "text": "Chasse les racketteurs."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Awa Diarra : plus personne n'ose sonner. Le garage de Bobigny cherche un chauffeur rapide, ça paierait le chauffage du local.",
		},
		{
			"act": 1, "hero": 0, "title": "Livraison 93", "contact": 0, "city": CityData.SAINT_DENIS, "start": Vector2(700.0, 480.0), "reward": 600,
			"steps": [
				{"do": "talk", "say": [["Awa", "Six pharmacies, des traitements qui ne peuvent pas attendre, et le livreur est en panne."],
					["Moussa", "Dis-leur d'ouvrir la porte et de se pousser."]]},
				{"do": "car", "at": Vector2(620.0, 480.0), "kind": &"citadine", "paint": Color(0.75, 0.75, 0.73), "text": "Prends la voiture de livraison."},
				{"do": "race", "time": 170.0, "points": [Vector2(840.0, 569.0), Vector2(880.0, 299.0), Vector2(650.0, 209.0), Vector2(400.0, 120.0), Vector2(200.0, 299.0), Vector2(330.0, 480.0)], "text": "Livre les pharmacies."},
			],
			"sms": "Awa Diarra : Moussa... la salle de boxe brûle. Viens vite.",
		},
		{
			"act": 1, "hero": 0, "title": "La salle de boxe", "contact": 0, "city": CityData.SAINT_DENIS, "start": Vector2(430.0, 659.0), "reward": 1200,
			"steps": [
				{"do": "talk", "say": [["Awa", "Vingt ans que Papa a ouvert cette salle. Il ne reste que les gants dans la vitrine."],
					["Moussa", "Qui ?"],
					["Awa", "Une voiture rouge. Elle tourne encore dans le quartier, ils filment le feu."],
					["Moussa", "Garde les gants. J'arrive."]]},
				{"do": "destroy", "at": Vector2(750.0, 569.0), "speed": 17.0, "text": "Rattrape les incendiaires."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Inès Vautrin : je suis journaliste. La société qui rachète les Tilleuls s'appelle Valmont Développement. Parlons-nous, à Aubervilliers.",
		},
		# --- Yanis, Marseille ---
		{
			"act": 1, "hero": 1, "title": "Les Cigales", "contact": 1, "city": CityData.MARSEILLE_NORD, "start": Vector2(440.0, 480.0), "reward": 300,
			"steps": [
				{"do": "talk", "say": [["Karim", "Yanis ! T'as rendu ta blouse de magasinier ou c'est eux qui te l'ont reprise ?"],
					["Yanis", "Le port ferme les quais nord. Quatre cents gars dehors, et moi avec."],
					["Karim", "Une cliente s'est fait voler sa voiture. Elle est en bas de Saint-Louis. Ramène-la et je t'embauche."]]},
				{"do": "car", "at": Vector2(560.0, 209.0), "kind": &"citadine", "paint": Color(0.1, 0.25, 0.45), "text": "Récupère la voiture de la cliente à Saint-Louis."},
				{"do": "deliver", "at": Vector2(620.0, 480.0), "time": 110.0, "text": "Ramène-la au garage de Karim, aux Cigales."},
			],
			"sms": "Karim Benali : t'as toujours conduit comme ça ? Ce soir ça court sur la Corniche. J'ai mis cent balles sur toi.",
		},
		{
			"act": 1, "hero": 1, "title": "La Corniche", "contact": 1, "city": CityData.MARSEILLE, "start": Vector2(450.0, 517.5), "reward": 900,
			"steps": [
				{"do": "talk", "say": [["Karim", "Le favori s'appelle Marcel. Le Gros Marcel. Il n'a jamais perdu."],
					["Yanis", "Il n'a jamais couru contre un mec qui paie son essence."]]},
				{"do": "car", "at": Vector2(520.0, 462.5), "paint": Color(0.75, 0.08, 0.06), "text": "Monte dans la voiture de course."},
				{"do": "race", "time": 150.0, "points": [Vector2(560.0, 407.5), Vector2(650.0, 352.5), Vector2(600.0, 187.5), Vector2(420.0, 187.5), Vector2(350.0, 77.5), Vector2(600.0, 77.5), Vector2(800.0, 187.5)], "text": "Passe tous les points de contrôle."},
			],
			"sms": "Karim Benali : Marcel digère mal. Ses gars font payer les commerçants du Panier, et ils disent que c'est à cause de toi.",
		},
		{
			"act": 1, "hero": 1, "title": "Le Panier", "contact": 1, "city": CityData.MARSEILLE, "start": Vector2(600.0, 297.5), "reward": 1100,
			"steps": [
				{"do": "talk", "say": [["Karim", "Ma tante a une boulangerie là-haut. Ils lui ont cassé la vitrine."],
					["Yanis", "Tata Zohra ? Celle des navettes ?"],
					["Karim", "Celle-là."],
					["Yanis", "Alors là, c'est personnel."]]},
				{"do": "goto", "at": Vector2(350.0, 77.5), "text": "Monte au Panier, derrière la Major."},
				{"do": "kill", "at": Vector2(350.0, 77.5), "count": 4, "text": "Débarrasse le quartier des hommes de Marcel."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Karim Benali : on a trouvé une liste sur eux. Tous les immeubles des Cigales, avec des dates. Marcel sait. Il file.",
		},
		{
			"act": 1, "hero": 1, "title": "Le Gros Marcel", "contact": 1, "city": CityData.MARSEILLE, "start": Vector2(700.0, 462.5), "reward": 1500,
			"steps": [
				{"do": "talk", "say": [["Karim", "Il a vidé son coffre et il traverse la ville."],
					["Yanis", "Vingt immeubles sur sa liste, dont celui de ma mère. Il va m'expliquer."]]},
				{"do": "destroy", "at": Vector2(850.0, 77.5), "speed": 19.0, "text": "Arrête la voiture du Gros Marcel."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Inès Vautrin : votre liste vient de chez Valmont Développement. J'ai la même pour la Seine-Saint-Denis. Appelez-moi, à la gare Saint-Charles ou ailleurs.",
		},
		# --- Loïc, Nantes ---
		{
			"act": 1, "hero": 2, "title": "Retour au pays", "contact": 2, "city": CityData.NANTES_NORD, "start": Vector2(350.0, 390.0), "reward": 300,
			"steps": [
				{"do": "talk", "say": [["Erwan", "Loïc ! Six ans aux chantiers de Saint-Nazaire et tu rentres chez ta mère sans prévenir ?"],
					["Loïc", "J'ai besoin de bosser, Erwan. N'importe quoi."],
					["Erwan", "Ma caisse est garée près du château des ducs. Ramène-la à l'atelier, sur l'île, et vite."]]},
				{"do": "car", "in": CityData.NANTES, "at": Vector2(620.0, 450.0), "paint": Color(0.42, 0.44, 0.47), "text": "Récupère la voiture d'Erwan près du château des ducs."},
				{"do": "deliver", "in": CityData.NANTES, "at": Vector2(500.0, 730.0), "time": 120.0, "text": "Ramène la voiture à l'atelier, sur l'Île de Nantes."},
			],
			"sms": "Erwan : t'es pas rouillé. Repasse à l'atelier, j'ai un souci avec les Morvan.",
		},
		{
			"act": 1, "hero": 2, "title": "Les frères Morvan", "contact": 2, "city": CityData.NANTES, "start": Vector2(420.0, 730.0), "reward": 800,
			"steps": [
				{"do": "talk", "say": [["Erwan", "Les frères Morvan me réclament cinq mille balles pour une partie de poker truquée."],
					["Loïc", "Et tu veux que je leur parle."],
					["Erwan", "Parle fort. Ils traînent au nord, vers Saint-Félix."]]},
				{"do": "goto", "at": Vector2(200.0, 100.0), "text": "Va voir les frères Morvan au nord de la ville."},
				{"do": "kill", "at": Vector2(200.0, 100.0), "count": 3, "text": "Règle le compte des frères Morvan."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Erwan : merci cousin. J'ai une livraison pour toi, passe me voir sur le quai.",
		},
		{
			"act": 1, "hero": 2, "title": "Livraison express", "contact": 2, "city": CityData.NANTES, "start": Vector2(100.0, 450.0), "reward": 600,
			"steps": [
				{"do": "talk", "say": [["Erwan", "Trois cents caisses de muscadet, sans étiquette. Le client attend à Rezé."],
					["Loïc", "Sans étiquette, hein ?"],
					["Erwan", "Il ferme dans une minute. Roule."]]},
				{"do": "car", "at": Vector2(300.0, 660.0), "kind": &"utilitaire", "paint": Color(0.85, 0.85, 0.83), "text": "Monte dans la camionnette chargée devant le Hangar à bananes."},
				{"do": "deliver", "at": Vector2(500.0, 940.0), "time": 80.0, "text": "Livre la marchandise à Rezé, de l'autre côté du bras de Pirmil."},
			],
			"sms": "Maman : Loïc, il y a des messieurs en costume dans la rue. Ils disent qu'on doit partir. Tu peux rentrer ?",
		},
		{
			"act": 1, "hero": 2, "title": "Avis d'expropriation", "contact": 5, "city": CityData.NANTES_NORD, "start": Vector2(160.0, 390.0), "reward": 1200,
			"steps": [
				{"do": "talk", "say": [["Maman", "Ils ont planté des piquets dans mes hortensias. Ils veulent raser tout le lotissement."],
					["Loïc", "On a la lettre ?"],
					["Maman", "Ton père a mis vingt-cinq ans à payer cette maison, Loïc."],
					["Loïc", "Rentre. Ferme les volets. Je vais leur rendre leurs piquets."]]},
				{"do": "goto", "at": Vector2(420.0, 299.0), "text": "Trouve les gros bras du promoteur, à l'est du lotissement."},
				{"do": "kill", "at": Vector2(420.0, 299.0), "count": 4, "text": "Fais-les partir du lotissement."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Sandrine Lafitte : Erwan m'a parlé de vous. Un certain Valmont lorgne aussi mes vignes. J'ai une voiture à faire descendre. Près de la cathédrale.",
		},
		# --- Acte II : les routes se croisent ---
		{
			"act": 2, "hero": 0, "title": "A6 de nuit", "contact": 6, "city": CityData.SAINT_DENIS, "start": Vector2(620.0, 749.0), "reward": 2500,
			"steps": [
				{"do": "talk", "say": [["Inès", "Un comptable de Valmont veut parler. Je l'ai caché à Lyon, il me manque ses dossiers."],
					["Moussa", "Et vous me demandez à moi ?"],
					["Inès", "Vous conduisez la nuit et on a brûlé votre salle de boxe. Oui, à vous."],
					["Moussa", "Lyon par l'A6. Je connais chaque station-service."]]},
				{"do": "car", "at": Vector2(700.0, 749.0), "paint": Color(0.06, 0.06, 0.07), "text": "Prends la berline chargée des dossiers."},
				{"do": "lose", "stars": 2, "text": "On t'a dénoncé. Sème la police."},
				{"do": "deliver", "in": CityData.LYON_EST, "at": Vector2(300.0, 389.0), "text": "Descends les dossiers à Vaulx-en-Velin par l'A6."},
			],
			"sms": "Inès Vautrin : j'ai les dossiers. Restez à Lyon, deux autres personnes doivent vous rencontrer.",
		},
		{
			"act": 2, "hero": 1, "title": "Autoroute du soleil", "contact": 1, "city": CityData.MARSEILLE_NORD, "start": Vector2(700.0, 480.0), "reward": 2500,
			"steps": [
				{"do": "talk", "say": [["Karim", "Marcel n'était qu'un sous-traitant. Le vrai patron est à Lyon, il s'appelle Valmont."],
					["Yanis", "Et la journaliste veut les ordinateurs de Marcel."],
					["Karim", "Ils sont dans l'utilitaire. Les bleus ont le signalement. Par l'A7, et tu ne t'arrêtes pas pour la vue."]]},
				{"do": "car", "at": Vector2(800.0, 480.0), "kind": &"utilitaire", "paint": Color(0.16, 0.18, 0.2), "text": "Récupère l'utilitaire de Karim."},
				{"do": "lose", "stars": 2, "text": "Ils t'attendaient. Sème la police."},
				{"do": "deliver", "in": CityData.LYON_EST, "at": Vector2(500.0, 569.0), "text": "Monte l'utilitaire à Bron par l'A7."},
			],
			"sms": "Inès Vautrin : les ordinateurs parlent. Ne repartez pas tout de suite.",
		},
		{
			"act": 2, "hero": 2, "title": "La route des vins", "contact": 3, "city": CityData.NANTES, "start": Vector2(600.0, 240.0), "reward": 1500,
			"steps": [
				{"do": "talk", "say": [["Sandrine", "Monsieur Kerjean. La berline noire près de la cathédrale est à moi."],
					["Sandrine", "Je la veux devant la place de la Bourse, à Bordeaux. Sans une rayure."],
					["Loïc", "Par l'A83. Compris."]]},
				{"do": "car", "at": Vector2(420.0, 240.0), "paint": Color(0.06, 0.06, 0.07), "text": "Monte dans la berline de Sandrine."},
				{"do": "deliver", "in": CityData.BORDEAUX, "at": Vector2(580.0, 549.5), "text": "Conduis la berline à Bordeaux, place de la Bourse (A83)."},
			],
			"sms": "Sandrine Lafitte : parfait. Les Girard ont pris un de mes entrepôts pour le compte de Valmont. Venez à la Grosse Cloche.",
		},
		{
			"act": 2, "hero": 2, "title": "Les Chartrons", "contact": 3, "city": CityData.BORDEAUX, "start": Vector2(520.0, 880.0), "reward": 1800,
			"steps": [
				{"do": "talk", "say": [["Sandrine", "Les Girard occupent mon entrepôt des Chartrons. Cinq hommes, armés."],
					["Loïc", "Ça fait beaucoup pour du vin."],
					["Sandrine", "Ça fait beaucoup d'argent, Monsieur Kerjean."]]},
				{"do": "goto", "at": Vector2(500.0, 160.0), "text": "Rends-toi aux entrepôts des Chartrons."},
				{"do": "kill", "at": Vector2(500.0, 160.0), "count": 5, "text": "Chasse les Girard de l'entrepôt."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Sandrine Lafitte : dans leur coffre, un plan de votre lotissement. Une journaliste, à Lyon, collectionne ces plans. Je vous prête une voiture, à Mérignac.",
		},
		{
			"act": 2, "hero": 2, "title": "De l'Atlantique au Rhône", "contact": 3, "city": CityData.MERIGNAC, "start": Vector2(400.0, 480.0), "reward": 2500,
			"steps": [
				{"do": "talk", "say": [["Sandrine", "Bordeaux, Marseille, puis le Rhône. La route est longue, la voiture est bonne."],
					["Loïc", "Je la ramène quand ?"],
					["Sandrine", "Quand Monsieur Valmont ne sera plus un sujet de conversation."]]},
				{"do": "car", "at": Vector2(300.0, 480.0), "kind": &"suv", "paint": Color(0.25, 0.05, 0.07), "text": "Prends la voiture prêtée par Sandrine."},
				{"do": "deliver", "in": CityData.LYON_EST, "at": Vector2(650.0, 389.0), "text": "Rejoins Lyon Est par l'A62, l'A9 puis l'A7."},
			],
			"sms": "Inès Vautrin : vous voilà tous les trois à Lyon. Place des Terreaux. Venez ensemble, et surtout venez vite.",
		},
		# --- Acte III : trois inconnus ---
		{
			"act": 3, "hero": TRIO, "title": "Trois inconnus", "contact": 6, "city": CityData.LYON, "start": Vector2(420.0, 240.0), "reward": 4000,
			"steps": [
				{"do": "talk", "say": [["Inès", "Moussa, Yanis, Loïc. Les Tilleuls, les Cigales, les Ajoncs. Même acheteur, même méthode, même mois."],
					["Loïc", "On m'avait pas dit qu'on serait trois."],
					["Yanis", "On m'avait pas dit qu'il y aurait un Breton."],
					["Moussa", "Vous réglerez ça plus tard. Il y a deux hommes en bas de chez elle."]]},
				{"do": "goto", "at": Vector2(400.0, 100.0), "text": "Monte à la Croix-Rousse."},
				{"do": "kill", "at": Vector2(400.0, 100.0), "count": 4, "text": "Débarrasse Inès de ses visiteurs."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Inès Vautrin : merci. Le comptable travaille à la Part-Dieu. Rejoignez-moi rive gauche.",
		},
		{
			"act": 3, "hero": TRIO, "title": "Le Crayon", "contact": 6, "city": CityData.LYON, "start": Vector2(780.0, 520.0), "reward": 4000,
			"steps": [
				{"do": "talk", "say": [["Inès", "Le comptable descend de la tour dans une minute. Yanis au volant, Moussa aux couvertures."],
					["Yanis", "Et le Breton ?"],
					["Loïc", "Le Breton prie pour ses suspensions."]]},
				{"do": "switch", "at": Vector2(840.0, 450.0), "hero": 1, "text": "Yanis attend au pied de la tour."},
				{"do": "car", "at": Vector2(900.0, 450.0), "kind": &"citadine", "paint": Color(0.62, 0.1, 0.08), "text": "Prends la voiture d'Inès, au pied de la Part-Dieu."},
				{"do": "deliver", "at": Vector2(350.0, 520.0), "time": 130.0, "text": "Rejoins la place Bellecour avant les hommes de Valmont."},
				{"do": "switch", "at": Vector2(350.0, 450.0), "hero": 0, "text": "Moussa couvre l'arrivée."},
				{"do": "kill", "at": Vector2(400.0, 380.0), "count": 4, "text": "Protège le comptable."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Inès Vautrin : les registres sont codés, et ils ont pris mon photographe. Vieux Lyon, vite.",
		},
		{
			"act": 3, "hero": TRIO, "title": "Les traboules", "contact": 6, "city": CityData.LYON, "start": Vector2(180.0, 240.0), "reward": 4500,
			"steps": [
				{"do": "talk", "say": [["Inès", "Ils retiennent Marco dans une cour derrière Saint-Jean. Je l'entends encore au téléphone."],
					["Moussa", "Restez en ligne avec lui. On entre par derrière."]]},
				{"do": "goto", "at": Vector2(170.0, 520.0), "time": 150.0, "text": "Fonce derrière la cathédrale Saint-Jean."},
				{"do": "kill", "at": Vector2(170.0, 520.0), "count": 5, "text": "Libère Marco."},
				{"do": "switch", "at": Vector2(140.0, 590.0), "hero": 2, "text": "Loïc a trouvé une camionnette."},
				{"do": "car", "at": Vector2(100.0, 590.0), "kind": &"utilitaire", "paint": Color(0.8, 0.8, 0.78), "text": "Prends la camionnette avec Marco."},
				{"do": "deliver", "at": Vector2(800.0, 170.0), "text": "Dépose Marco rive gauche, loin du Vieux Lyon."},
			],
			"sms": "Inès Vautrin : Marco a des photos. Valmont possède un circuit clandestin. Il faut s'y montrer.",
		},
		{
			"act": 3, "hero": TRIO, "title": "Nuit des quais", "contact": 6, "city": CityData.LYON, "start": Vector2(770.0, 100.0), "reward": 5000,
			"steps": [
				{"do": "talk", "say": [["Inès", "Les pilotes de Valmont courent tous les soirs entre les deux fleuves. Le vainqueur est reçu en personne."],
					["Yanis", "Je ne voudrais pas me vanter."],
					["Loïc", "Si, si, vas-y. On a l'habitude."]]},
				{"do": "switch", "at": Vector2(800.0, 170.0), "hero": 1, "text": "Yanis est sur la ligne de départ."},
				{"do": "car", "at": Vector2(850.0, 170.0), "paint": Color(0.05, 0.12, 0.35), "text": "Monte dans la voiture de course."},
				{"do": "race", "time": 210.0, "points": [Vector2(780.0, 310.0), Vector2(400.0, 380.0), Vector2(350.0, 660.0), Vector2(180.0, 730.0), Vector2(130.0, 870.0), Vector2(450.0, 870.0), Vector2(800.0, 800.0), Vector2(900.0, 590.0)], "text": "Passe tous les points de contrôle."},
			],
			"sms": "Yanis : j'ai vu Valmont. Costume bleu, mains propres. Son fourgon de contrats part demain de Vénissieux.",
		},
		{
			"act": 3, "hero": TRIO, "title": "Le fourgon", "contact": 6, "city": CityData.LYON_EST, "start": Vector2(500.0, 749.0), "reward": 6000,
			"steps": [
				{"do": "talk", "say": [["Moussa", "Il y a tous les actes de vente dedans. Les vôtres, les miens."],
					["Yanis", "Je le bloque, tu ouvres, le Breton fait diversion."],
					["Loïc", "Il a un prénom, le Breton."],
					["Yanis", "Loïc fait diversion."]]},
				{"do": "destroy", "at": Vector2(650.0, 569.0), "speed": 20.0, "text": "Intercepte le fourgon de Valmont."},
				{"do": "switch", "at": Vector2(560.0, 749.0), "hero": 0, "text": "Moussa récupère les contrats."},
				{"do": "kill", "at": Vector2(640.0, 749.0), "count": 5, "text": "Écarte l'escorte."},
				{"do": "switch", "at": Vector2(300.0, 839.0), "hero": 2, "text": "Loïc attire la police ailleurs."},
				{"do": "survive", "stars": 3, "time": 60.0, "text": "Fais diversion."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Inès Vautrin : on a les actes. Valmont le sait. Il va frapper vos quartiers. Rentrez chez vous, tous les trois.",
		},
		# --- Acte IV : défendre sa rue ---
		{
			"act": 4, "hero": 0, "title": "Les Tilleuls ne tomberont pas", "contact": 0, "city": CityData.SAINT_DENIS, "start": Vector2(330.0, 480.0), "reward": 6000,
			"steps": [
				{"do": "talk", "say": [["Awa", "Ils ont coupé l'eau et l'ascenseur. Et là, il y a des hommes dans le hall B."],
					["Moussa", "Fais monter tout le monde au cinquième. Je m'occupe du rez-de-chaussée."]]},
				{"do": "kill", "at": Vector2(480.0, 480.0), "count": 6, "text": "Dégage le bas de l'immeuble."},
				{"do": "goto", "at": Vector2(330.0, 659.0), "time": 90.0, "text": "Une deuxième équipe arrive par La Courneuve."},
				{"do": "kill", "at": Vector2(330.0, 659.0), "count": 4, "text": "Arrête la deuxième équipe."},
				{"do": "survive", "stars": 4, "time": 75.0, "text": "Delorme envoie la BRI. Tiens le temps qu'Awa filme."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Awa Diarra : deux millions de vues. Le préfet a gelé l'expulsion. Papa serait fier.",
		},
		{
			"act": 4, "hero": 1, "title": "Nuit blanche aux Cigales", "contact": 1, "city": CityData.MARSEILLE_NORD, "start": Vector2(440.0, 480.0), "reward": 6000,
			"steps": [
				{"do": "talk", "say": [["Karim", "Les pelleteuses sont au pied de la tour. À quatre heures du matin !"],
					["Yanis", "Personne ne détruit rien avant le café."]]},
				{"do": "kill", "at": Vector2(570.0, 480.0), "count": 6, "text": "Chasse l'équipe de démolition."},
				{"do": "destroy", "at": Vector2(650.0, 389.0), "speed": 21.0, "text": "Le chef de chantier s'enfuit avec les arrêtés signés."},
				{"do": "car", "at": Vector2(570.0, 480.0), "kind": &"citadine", "paint": Color(0.75, 0.75, 0.73), "text": "Prends la voiture de Karim."},
				{"do": "deliver", "at": Vector2(200.0, 569.0), "time": 150.0, "text": "Porte les arrêtés à l'avocate, à L'Estaque."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Karim Benali : l'avocate dit que les signatures sont fausses. Delorme a tout validé lui-même.",
		},
		{
			"act": 4, "hero": 2, "title": "Terre brûlée", "contact": 3, "city": CityData.BORDEAUX, "start": Vector2(250.0, 420.0), "reward": 6000,
			"steps": [
				{"do": "talk", "say": [["Sandrine", "Trois générations de vin parties en fumée. L'incendiaire fuit vers le sud."],
					["Sandrine", "Je ne vous demande pas de me le ramener."]]},
				{"do": "destroy", "at": Vector2(450.0, 680.0), "speed": 21.0, "text": "Rattrape l'incendiaire."},
				{"do": "goto", "at": Vector2(600.0, 160.0), "text": "Retourne aux Chartrons : ils reviennent finir le travail."},
				{"do": "kill", "at": Vector2(600.0, 160.0), "count": 6, "text": "Défends ce qu'il reste des chais."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Maman : ils sont revenus, mon grand. Avec des camions cette fois. Toute la rue est dehors.",
		},
		{
			"act": 4, "hero": 2, "title": "La rue des Ajoncs", "contact": 5, "city": CityData.NANTES_NORD, "start": Vector2(160.0, 390.0), "reward": 6500,
			"steps": [
				{"do": "talk", "say": [["Maman", "Monsieur Le Goff a sorti son tuyau d'arrosage. Fais quelque chose avant qu'il arrose tout le monde."],
					["Loïc", "Rentrez tous. Je m'en charge."]]},
				{"do": "kill", "at": Vector2(260.0, 390.0), "count": 6, "text": "Protège le lotissement."},
				{"do": "car", "at": Vector2(350.0, 390.0), "kind": &"suv", "paint": Color(0.06, 0.06, 0.07), "text": "Prends leur voiture : les plans sont dedans."},
				{"do": "lose", "stars": 3, "text": "Sème la police."},
				{"do": "deliver", "at": Vector2(600.0, 120.0), "text": "Cache la voiture à La Chapelle-sur-Erdre."},
			],
			"sms": "Inès Vautrin : avec les plans, les arrêtés et la vidéo, on tient tout le monde. Delorme est à Montparnasse. Finissons-en.",
		},
		# --- Acte V : Paris ---
		{
			"act": 5, "hero": TRIO, "title": "Flic ripou", "contact": 4, "city": CityData.PARIS, "start": Vector2(650.0, 1237.0), "reward": 8000,
			"steps": [
				{"do": "talk", "say": [["Delorme", "Trois petits rien du tout, et vous faites trembler un ministère. Donnez-moi les originaux."],
					["Moussa", "On les a déjà donnés. À tout le monde."],
					["Delorme", "Alors je n'ai plus de raison de retenir la BRI."]]},
				{"do": "survive", "stars": 4, "time": 90.0, "text": "Survis à la BRI."},
				{"do": "lose", "text": "Sème la police."},
				{"do": "switch", "at": Vector2(430.0, 1152.0), "hero": 1, "text": "Yanis a repéré la voiture de Delorme."},
				{"do": "destroy", "at": Vector2(650.0, 1067.0), "speed": 21.0, "text": "Rattrape Delorme."},
			],
			"sms": "Inès Vautrin : Delorme s'en est sorti à pied. Il se terre à Montmartre avec ses derniers fidèles.",
		},
		{
			"act": 5, "hero": TRIO, "title": "Montmartre", "contact": 6, "city": CityData.PARIS, "start": Vector2(1300.0, 472.0), "reward": 10000,
			"steps": [
				{"do": "talk", "say": [["Loïc", "Il s'est servi de tout le monde d'un bout à l'autre du pays."],
					["Yanis", "Ça se termine sur la butte."],
					["Moussa", "Ce soir. Ensemble."]]},
				{"do": "goto", "at": Vector2(650.0, 217.0), "text": "Monte à Montmartre."},
				{"do": "kill", "at": Vector2(650.0, 217.0), "count": 6, "text": "Arrête Delorme et sa garde rapprochée."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Inès Vautrin : mon journal imprime à minuit. Les camions partent de République, et Valmont a lâché ses chiens.",
		},
		{
			"act": 5, "hero": TRIO, "title": "Édition spéciale", "contact": 6, "city": CityData.PARIS, "start": Vector2(1000.0, 727.0), "reward": 10000,
			"steps": [
				{"do": "talk", "say": [["Inès", "Toute l'affaire, en une. Trois camions, un par héros."],
					["Yanis", "Elle a dit héros."],
					["Moussa", "Conduis."]]},
				{"do": "car", "at": Vector2(1100.0, 642.0), "kind": &"utilitaire", "paint": Color(0.75, 0.74, 0.7), "text": "Prends le camion de l'imprimerie."},
				{"do": "race", "time": 260.0, "points": [Vector2(1200.0, 472.0), Vector2(900.0, 387.0), Vector2(600.0, 472.0), Vector2(400.0, 557.0), Vector2(180.0, 727.0), Vector2(500.0, 727.0)], "text": "Livre les kiosques."},
				{"do": "lose", "stars": 3, "text": "Sème la police."},
			],
			"sms": "Inès Vautrin : toute la France a lu son nom. Valmont est rive gauche, avec ce qu'il lui reste d'hommes.",
		},
		{
			"act": 5, "hero": TRIO, "title": "Dernière tournée", "contact": 6, "city": CityData.PARIS, "start": Vector2(400.0, 1322.0), "reward": 25000,
			"steps": [
				{"do": "talk", "say": [["Inès", "La police ne bougera pas avant demain matin. Il sera à Genève."],
					["Moussa", "Alors on n'attend pas demain matin."],
					["Loïc", "Je prends la porte."],
					["Yanis", "Je prends le volant."]]},
				{"do": "switch", "at": Vector2(820.0, 1237.0), "hero": 0, "text": "Moussa ouvre le chemin."},
				{"do": "kill", "at": Vector2(900.0, 1237.0), "count": 8, "text": "Élimine la garde de Valmont."},
				{"do": "switch", "at": Vector2(1100.0, 1322.0), "hero": 1, "text": "Valmont s'enfuit : Yanis l'attend."},
				{"do": "destroy", "at": Vector2(1200.0, 1322.0), "speed": 22.0, "text": "Arrête Valmont."},
				{"do": "switch", "at": Vector2(1000.0, 1237.0), "hero": 2, "text": "Loïc retient le GIGN."},
				{"do": "survive", "stars": 5, "time": 90.0, "text": "Le GIGN boucle le quartier. Tiens bon."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Awa Diarra : vous êtes attendus aux Tilleuls dimanche. Amène ton Marseillais et ton Breton. La maman de Loïc apporte le far.",
		},
	]


const SIDE_JOBS: Array[String] = ["Course de rue", "Livraison", "Contrat", "Vol sur commande", "Cavale"]


## Boulot annexe dans `city` : 0 course, 1 livraison, 2 contrat, 3 vol, 4 cavale. Points tirés sur des carrefours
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
		3:
			var v := _road_point(city, from, 120.0, 350.0, rng)
			return {"title": SIDE_JOBS[3], "reward": 1200, "steps": [
				{"do": "car", "at": v, "kind": Vehicle.KINDS.keys()[rng.randi() % Vehicle.KINDS.size()], "paint": Color(0.55, 0.42, 0.08), "text": "Vole la voiture commandée."},
				{"do": "lose", "stars": 2, "text": "L'alarme a sonné. Sème la police."},
				{"do": "deliver", "at": _road_point(city, v, 300.0, 700.0, rng), "text": "Livre la voiture au garage."}]}
		4:
			return {"title": SIDE_JOBS[4], "reward": 1500, "steps": [
				{"do": "survive", "stars": 3, "time": 75.0, "text": "Fais diversion : tiens jusqu'à la fin du chrono."},
				{"do": "lose", "text": "Sème la police."}]}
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

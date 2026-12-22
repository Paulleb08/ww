class_name MissionData
## Histoire de Loïc Kerjean (25 missions en deux actes) et boulots annexes générés.
##
## Une mission : {title, contact, city, start (local), reward, steps, sms (message reçu après)}.
## Une étape : {do, text, ...} ; positions en coordonnées locales de la ville de la mission
## (ou de la ville "in"), recalées sur l'axe de la rue est-ouest la plus proche.
##   talk    : say = [[qui, réplique], ...]
##   car     : at, paint, kind — monter dans la voiture de mission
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
	{"name": "Inès Vautrin", "idle": "Je recoupe mes sources. Gardez votre téléphone allumé."},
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
			"sms": "Inès Vautrin : je suis journaliste à Lyon. Delorme n'était qu'un exécutant. Venez place des Terreaux avant qu'ils m'enterrent.",
		},
		# --- Acte II : l'enquête d'Inès ---
		{
			"title": "Entre Rhône et Saône", "contact": 5, "city": 4, "start": Vector2(420.0, 240.0), "reward": 4000,
			"steps": [
				{"do": "talk", "say": [["Inès", "Delorme touchait de l'argent d'un consortium immobilier. Le nom sur les virements, c'est Valmont."],
					["Loïc", "Et ils savent que vous savez."], ["Inès", "Deux hommes attendent en bas de chez moi depuis hier soir. À la Croix-Rousse."]]},
				{"do": "goto", "at": Vector2(400.0, 100.0), "text": "Monte à la Croix-Rousse."},
				{"do": "kill", "at": Vector2(400.0, 100.0), "count": 4, "text": "Débarrasse Inès de ses visiteurs."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Inès Vautrin : merci. Ma source travaille à la Part-Dieu. Rejoignez-moi rive gauche.",
		},
		{
			"title": "Le Crayon", "contact": 5, "city": 4, "start": Vector2(780.0, 520.0), "reward": 3500,
			"steps": [
				{"do": "talk", "say": [["Inès", "Un comptable de Valmont veut parler. Il descend de la tour dans une minute, avec les registres."],
					["Inès", "Prenez ma voiture et ramenez-le-moi place Bellecour. Entier."]]},
				{"do": "car", "at": Vector2(900.0, 450.0), "kind": &"citadine", "paint": Color(0.62, 0.1, 0.08), "text": "Prends la voiture d'Inès, au pied de la Part-Dieu."},
				{"do": "deliver", "at": Vector2(350.0, 520.0), "time": 130.0, "text": "Rejoins la place Bellecour avant les hommes de Valmont."},
			],
			"sms": "Inès Vautrin : les registres sont codés. La clé part vers le sud dans un fourgon.",
		},
		{
			"title": "Le fourgon blindé", "contact": 5, "city": 4, "start": Vector2(180.0, 660.0), "reward": 4500,
			"steps": [
				{"do": "talk", "say": [["Inès", "La clé des registres voyage en ce moment même. Une voiture rouge, rive gauche."],
					["Loïc", "Je suppose qu'elle ne s'arrêtera pas si je fais des appels de phares."]]},
				{"do": "destroy", "at": Vector2(800.0, 730.0), "speed": 21.0, "text": "Intercepte la voiture de Valmont."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Inès Vautrin : j'ai de quoi remplir trois unes. Mais ils ont pris mon photographe. Vieux Lyon, vite.",
		},
		{
			"title": "Les traboules", "contact": 5, "city": 4, "start": Vector2(180.0, 240.0), "reward": 5000,
			"steps": [
				{"do": "talk", "say": [["Inès", "Ils retiennent Marco dans une cour derrière Saint-Jean. Je l'entends encore au téléphone."],
					["Loïc", "Restez en ligne avec lui. J'arrive par derrière."]]},
				{"do": "goto", "at": Vector2(170.0, 520.0), "time": 150.0, "text": "Fonce derrière la cathédrale Saint-Jean."},
				{"do": "kill", "at": Vector2(170.0, 520.0), "count": 5, "text": "Libère Marco."},
				{"do": "car", "at": Vector2(100.0, 590.0), "kind": &"utilitaire", "paint": Color(0.8, 0.8, 0.78), "text": "Prends la camionnette avec Marco."},
				{"do": "deliver", "at": Vector2(800.0, 170.0), "text": "Dépose Marco rive gauche, loin du Vieux Lyon."},
			],
			"sms": "Inès Vautrin : Marco a des photos. Valmont possède un circuit clandestin. Il faut s'y montrer.",
		},
		{
			"title": "Nuit des quais", "contact": 5, "city": 4, "start": Vector2(770.0, 100.0), "reward": 5000,
			"steps": [
				{"do": "talk", "say": [["Inès", "Les pilotes de Valmont courent tous les soirs entre les deux fleuves. Gagnez, il vous recevra."],
					["Loïc", "Il me recevra. Et ensuite ?"], ["Inès", "Ensuite on saura où il dort."]]},
				{"do": "car", "at": Vector2(850.0, 170.0), "paint": Color(0.05, 0.12, 0.35), "text": "Monte dans la voiture de course."},
				{"do": "race", "time": 210.0, "text": "Passe tous les points de contrôle.",
					"points": [Vector2(780.0, 310.0), Vector2(400.0, 380.0), Vector2(350.0, 660.0), Vector2(180.0, 730.0), Vector2(130.0, 870.0), Vector2(450.0, 870.0), Vector2(800.0, 800.0), Vector2(900.0, 590.0)]},
			],
			"sms": "Karim Benali : le Breton ! Valmont vient d'acheter la moitié du port. Faut que tu redescendes.",
		},
		{
			"title": "Autoroute du soleil", "contact": 2, "city": 4, "start": Vector2(850.0, 870.0), "reward": 5500,
			"steps": [
				{"do": "talk", "say": [["Karim", "J'ai un utilitaire planqué à Lyon, avec de quoi équiper toute mon équipe."],
					["Karim", "Descends-le-moi sur la Canebière par l'A7. Les bleus ont le signalement."]]},
				{"do": "car", "at": Vector2(780.0, 940.0), "kind": &"utilitaire", "paint": Color(0.16, 0.18, 0.2), "text": "Récupère l'utilitaire de Karim."},
				{"do": "lose", "stars": 2, "text": "Ils t'attendaient. Sème la police."},
				{"do": "deliver", "in": 3, "at": Vector2(600.0, 297.5), "text": "Conduis l'utilitaire à Marseille par l'A7."},
			],
			"sms": "Karim Benali : ils ont posé leurs hommes devant le Vélodrome. On les vire ce soir.",
		},
		{
			"title": "Le port est à nous", "contact": 2, "city": 3, "start": Vector2(600.0, 462.5), "reward": 6000,
			"steps": [
				{"do": "talk", "say": [["Karim", "Ils sont six, à l'est du stade. Après, faudra tenir, frère : la BRI est en route."],
					["Loïc", "Comme à Montparnasse."], ["Karim", "En plus ensoleillé."]]},
				{"do": "goto", "at": Vector2(900.0, 407.5), "text": "Rejoins les hommes de Valmont près du Vélodrome."},
				{"do": "kill", "at": Vector2(900.0, 407.5), "count": 6, "text": "Nettoie le quartier."},
				{"do": "survive", "stars": 4, "time": 75.0, "text": "Tiens le temps que l'équipe de Karim s'installe."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Sandrine Lafitte : Valmont m'a proposé de me racheter. J'ai refusé. Mes chais brûlent. Venez.",
		},
		{
			"title": "Terre brûlée", "contact": 1, "city": 2, "start": Vector2(250.0, 420.0), "reward": 6500,
			"steps": [
				{"do": "talk", "say": [["Sandrine", "Trois générations de vin parties en fumée. L'incendiaire fuit vers le sud."],
					["Sandrine", "Je ne vous demande pas de me le ramener."]]},
				{"do": "destroy", "at": Vector2(450.0, 680.0), "speed": 22.0, "text": "Rattrape l'incendiaire."},
				{"do": "goto", "at": Vector2(600.0, 160.0), "text": "Retourne aux Chartrons : ils reviennent finir le travail."},
				{"do": "kill", "at": Vector2(600.0, 160.0), "count": 6, "text": "Défends ce qu'il reste des chais."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Erwan : Loïc, des types en costume mesurent l'atelier. Ils disent que l'île leur appartient.",
		},
		{
			"title": "L'île", "contact": 0, "city": 0, "start": Vector2(500.0, 660.0), "reward": 6500,
			"steps": [
				{"do": "talk", "say": [["Erwan", "Valmont veut raser l'atelier pour faire des lofts. Ils ont même déjà la maquette."],
					["Loïc", "On va leur rendre la maquette."]]},
				{"do": "kill", "at": Vector2(620.0, 730.0), "count": 5, "text": "Chasse les hommes de Valmont de l'île."},
				{"do": "car", "at": Vector2(700.0, 660.0), "kind": &"suv", "paint": Color(0.05, 0.05, 0.055), "text": "Prends leur voiture : les plans sont dedans."},
				{"do": "lose", "stars": 3, "text": "Sème la police."},
				{"do": "deliver", "at": Vector2(300.0, 170.0), "text": "Cache la voiture au nord de la ville."},
			],
			"sms": "Inès Vautrin : les plans prouvent tout. Valmont signe la vente demain à Paris. Apportez-les-moi.",
		},
		{
			"title": "A11", "contact": 5, "city": 0, "start": Vector2(850.0, 240.0), "reward": 7000,
			"steps": [
				{"do": "talk", "say": [["Inès", "Mon journal imprime à minuit. Il me faut les plans au Louvre avant."],
					["Loïc", "Nantes-Paris. J'ai connu pire comme trajet."]]},
				{"do": "car", "at": Vector2(900.0, 310.0), "paint": Color(0.5, 0.52, 0.55), "text": "Monte dans la berline."},
				{"do": "deliver", "in": 1, "at": Vector2(450.0, 812.0), "time": 420.0, "text": "Rejoins le Louvre par l'A11 avant l'impression."},
			],
			"sms": "Inès Vautrin : c'est à l'imprimerie. Il leur reste une nuit pour nous faire taire.",
		},
		{
			"title": "Édition spéciale", "contact": 5, "city": 1, "start": Vector2(1000.0, 727.0), "reward": 7500,
			"steps": [
				{"do": "talk", "say": [["Inès", "Trois camions partent livrer les kiosques. Valmont a lâché ses chiens."],
					["Inès", "Prenez le premier. Ouvrez la route."]]},
				{"do": "car", "at": Vector2(1100.0, 642.0), "kind": &"utilitaire", "paint": Color(0.75, 0.74, 0.7), "text": "Prends le camion de l'imprimerie."},
				{"do": "race", "time": 260.0, "text": "Livre les kiosques.",
					"points": [Vector2(1200.0, 472.0), Vector2(900.0, 387.0), Vector2(600.0, 472.0), Vector2(400.0, 557.0), Vector2(180.0, 727.0), Vector2(500.0, 727.0)]},
				{"do": "lose", "stars": 3, "text": "Sème la police."},
			],
			"sms": "Inès Vautrin : toute la France a lu son nom. Valmont est rive gauche, avec ce qu'il lui reste d'hommes.",
		},
		{
			"title": "Dernière tournée", "contact": 5, "city": 1, "start": Vector2(400.0, 1322.0), "reward": 25000,
			"steps": [
				{"do": "talk", "say": [["Inès", "La police ne bougera pas avant demain matin. Il sera à Genève."],
					["Loïc", "Alors il ne faut pas attendre demain matin."]]},
				{"do": "goto", "at": Vector2(900.0, 1237.0), "text": "Trouve la planque de Valmont, rive gauche."},
				{"do": "kill", "at": Vector2(900.0, 1237.0), "count": 8, "text": "Élimine la garde de Valmont."},
				{"do": "destroy", "at": Vector2(1200.0, 1322.0), "speed": 23.0, "text": "Valmont s'enfuit. Arrête-le."},
				{"do": "survive", "stars": 5, "time": 90.0, "text": "Le GIGN boucle le quartier. Tiens bon."},
				{"do": "lose", "text": "Sème la police."},
			],
			"sms": "Maman : mon grand, j'ai vu Paris aux infos. Rentre à la maison, il y a du far breton.",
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

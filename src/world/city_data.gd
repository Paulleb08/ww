class_name CityData
## Profils des cinq villes (0-4) et de leurs banlieues (5-9). Coordonnées locales en mètres depuis le coin nord-ouest de la tuile
## (x vers l'est, z vers le sud). La géographie réelle est compressée mais respectée :
## fleuves, côtes et monuments sont à leur place relative.
##
## Grille : rue k de street_x(k) = ring + k·pitch à +street ; îlot (i, j) entre deux rues.
## "districts" : [emprise, nom] affichés à l'écran ; "boards" : [îlot, nom] panneaux de quartier.
## Les rectangles d'eau et d'esplanades ci-dessous sont calés sur cette grille.


enum { NANTES, PARIS, BORDEAUX, MARSEILLE, LYON, NANTES_NORD, SAINT_DENIS, MERIGNAC, MARSEILLE_NORD, LYON_EST }


static func profiles() -> Array[Dictionary]:
	return [
		{
			"id": &"nantes", "name": "Nantes",
			"origin": Vector2(-3500.0, -500.0), "size": 1000.0,
			"pitch": 70.0, "street": 12.0, "ring": 24.0, "bridge_every": 3, "tree_every": 4,
			"stone": Color(0.87, 0.85, 0.78), "roof": Color(0.24, 0.26, 0.3), "roof_kind": "gable", "tint_var": 0.04,
			"style": "old_town", "sign": "NANTES / NAONED", "green_line": true,
			"districts": [[Rect2(0.0, 584.0, 1000.0, 222.0), "Île de Nantes"], [Rect2(600.0, 200.0, 260.0, 330.0), "Bouffay"], [Rect2(0.0, 864.0, 1000.0, 136.0), "Rezé"],
				[Rect2(380.0, 240.0, 220.0, 290.0), "Graslin"], [Rect2(0.0, 0.0, 1000.0, 200.0), "Saint-Félix"], [Rect2(0.0, 200.0, 380.0, 326.0), "Chantenay"]],
			# Île de Nantes : halles industrielles (Machines de l'île, chantiers navals).
			"zones": [{"rect": Rect2(0.0, 596.0, 1000.0, 198.0), "style": "industrial"}],
			# Loire : bras de la Madeleine (nord) et bras de Pirmil (sud) autour de l'Île de Nantes.
			"water": [Rect2(0.0, 526.0, 1000.0, 58.0), Rect2(0.0, 806.0, 1000.0, 58.0)],
			"bridges": true,
			"landmarks": [
				{"type": "hangar_bananes", "pos": Vector2(65.0, 615.0), "clear": Rect2(36.0, 596.0, 338.0, 58.0)},
				{"type": "titan_crane", "pos": Vector2(170.0, 606.0), "rot": 0.4, "color": Color(0.88, 0.64, 0.08)},
				{"type": "titan_crane", "pos": Vector2(330.0, 606.0), "rot": -0.3, "color": Color(0.5, 0.52, 0.54)},
				{"type": "chateau", "pos": Vector2(730.0, 450.0), "clear": Rect2(666.0, 386.0, 128.0, 128.0)},
				{"type": "cathedrale_nantes", "pos": Vector2(730.0, 275.0), "clear": Rect2(666.0, 246.0, 128.0, 58.0)},
				{"type": "tour_bretagne", "pos": Vector2(485.0, 345.0), "clear": Rect2(456.0, 316.0, 58.0, 58.0)},
				{"type": "elephant", "blocks": Rect2i(5, 8, 1, 1)},
				{"type": "tour_lu", "blocks": Rect2i(11, 6, 1, 1)},
			],
			"spawn": Vector2(500.0, 660.0), # Île de Nantes : l'atelier de Loïc
		},
		{
			"id": &"paris", "name": "Paris",
			"origin": Vector2(1000.0, -3000.0), "size": 1500.0,
			"pitch": 85.0, "street": 14.0, "ring": 40.0, "bridge_every": 1, "tree_every": 3,
			"stone": Color(0.83, 0.77, 0.65), "roof": Color(0.34, 0.36, 0.41), "roof_kind": "mansard", "tint_var": 0.04,
			"style": "haussmann", "morris": true, "sign": "PARIS",
			"districts": [[Rect2(0.0, 0.0, 140.0, 570.0), "La Défense"], [Rect2(140.0, 400.0, 340.0, 350.0), "Champs-Élysées"], [Rect2(560.0, 100.0, 420.0, 290.0), "Montmartre"],
				[Rect2(480.0, 400.0, 320.0, 340.0), "Opéra"], [Rect2(800.0, 640.0, 160.0, 260.0), "Beaubourg"], [Rect2(960.0, 560.0, 220.0, 340.0), "Le Marais"],
				[Rect2(734.0, 944.0, 156.0, 76.0), "Île de la Cité"], [Rect2(720.0, 1060.0, 420.0, 440.0), "Quartier latin"], [Rect2(0.0, 1145.0, 390.0, 355.0), "Champ-de-Mars"],
				[Rect2(390.0, 1060.0, 330.0, 440.0), "Montparnasse"], [Rect2(480.0, 740.0, 320.0, 164.0), "Le Louvre"], [Rect2(1100.0, 0.0, 400.0, 560.0), "Belleville"], [Rect2(1140.0, 1060.0, 360.0, 440.0), "Bercy"]],
			"zones": [
				{"rect": Rect2(0.0, 0.0, 1500.0, 380.0), "style": "faubourg"},
				{"rect": Rect2(950.0, 0.0, 550.0, 300.0), "style": "grands_ensembles"},
			],
			# Seine : entre au sud-est (Bercy), remonte au centre autour de l'Île de la Cité,
			# redescend vers le sud-ouest (Tour Eiffel).
			"water": [
				Rect2(0.0, 1074.0, 309.0, 71.0),
				Rect2(309.0, 904.0, 71.0, 241.0),
				Rect2(380.0, 904.0, 354.0, 156.0),
				Rect2(734.0, 904.0, 156.0, 40.0),
				Rect2(734.0, 1020.0, 156.0, 40.0),
				Rect2(890.0, 904.0, 184.0, 156.0),
				Rect2(1074.0, 989.0, 426.0, 71.0),
			],
			"bridges": true,
			"landmarks": [
				{"type": "eiffel", "pos": Vector2(217.0, 1237.0), "clear": Rect2(139.0, 1159.0, 156.0, 156.0)},
				{"type": "arc", "pos": Vector2(259.5, 514.5), "clear": Rect2(224.0, 479.0, 71.0, 71.0)},
				{"type": "sacre_coeur", "pos": Vector2(812.0, 217.0), "clear": Rect2(734.0, 139.0, 156.0, 156.0)},
				{"type": "louvre", "pos": Vector2(642.0, 854.5), "clear": Rect2(564.0, 819.0, 156.0, 71.0)},
				{"type": "notre_dame", "pos": Vector2(812.0, 982.0), "clear": Rect2(734.0, 944.0, 156.0, 76.0)},
				{"type": "montparnasse", "pos": Vector2(514.5, 1279.5), "clear": Rect2(479.0, 1244.0, 71.0, 71.0)},
				{"type": "garnier", "blocks": Rect2i(7, 6, 1, 1)},
				{"type": "concorde", "blocks": Rect2i(4, 8, 1, 1)},
				{"type": "invalides", "blocks": Rect2i(4, 13, 1, 1)},
				{"type": "pantheon", "blocks": Rect2i(9, 14, 1, 1)},
				{"type": "pompidou", "blocks": Rect2i(9, 8, 1, 1)},
				{"type": "moulin", "blocks": Rect2i(6, 3, 1, 1)},
				{"type": "grande_arche", "blocks": Rect2i(0, 5, 1, 1)},
				{"type": "tour_defense", "blocks": Rect2i(0, 3, 1, 1), "size": Vector3(38.0, 185.0, 30.0), "color": Color(0.2, 0.3, 0.36)},
				{"type": "tour_defense", "blocks": Rect2i(0, 2, 1, 1), "size": Vector3(30.0, 150.0, 44.0), "color": Color(0.5, 0.44, 0.36)},
				{"type": "tour_defense", "blocks": Rect2i(0, 1, 1, 1), "size": Vector3(34.0, 210.0, 34.0), "color": Color(0.13, 0.16, 0.2)},
			],
			"spawn": Vector2(650.0, 800.0),
		},
		{
			"id": &"bordeaux", "name": "Bordeaux",
			"origin": Vector2(-3000.0, 1500.0), "size": 1000.0,
			"pitch": 65.0, "street": 11.0, "ring": 24.0, "bridge_every": 3, "tree_every": 3,
			"stone": Color(0.9, 0.82, 0.64), "roof": Color(0.6, 0.34, 0.25), "roof_kind": "gable", "tint_var": 0.04,
			"style": "old_town", "sign": "BORDEAUX", "shutters": [Color(0.42, 0.44, 0.42), Color(0.5, 0.47, 0.4), Color(0.2, 0.25, 0.26)],
			"districts": [[Rect2(400.0, 0.0, 415.0, 290.0), "Les Chartrons"], [Rect2(560.0, 290.0, 260.0, 190.0), "Quinconces"], [Rect2(480.0, 480.0, 270.0, 200.0), "Saint-Pierre"],
				[Rect2(934.0, 0.0, 66.0, 1000.0), "La Bastide"], [Rect2(400.0, 680.0, 415.0, 320.0), "Saint-Michel"]],
			"zones": [{"rect": Rect2(400.0, 0.0, 415.0, 290.0), "style": "warehouse"}], # Chartrons
			# Garonne en croissant (port de la Lune) : la rive gauche épouse la courbe.
			"water": [Rect2(815.0, 0.0, 119.0, 414.0), Rect2(750.0, 414.0, 119.0, 260.0), Rect2(815.0, 674.0, 119.0, 326.0)],
			"bridges": true,
			"landmarks": [
				{"type": "bourse", "pos": Vector2(679.5, 549.5), "clear": Rect2(620.0, 490.0, 119.0, 119.0)},
				{"type": "girondins", "pos": Vector2(679.5, 354.5), "clear": Rect2(620.0, 295.0, 119.0, 119.0)},
				{"type": "chaban", "pos": Vector2(874.5, 224.5)},
				{"type": "cathedrale_bordeaux", "pos": Vector2(354.5, 582.0), "clear": Rect2(295.0, 555.0, 119.0, 54.0)},
				{"type": "grosse_cloche", "pos": Vector2(517.0, 777.0), "clear": Rect2(490.0, 750.0, 54.0, 54.0)},
				{"type": "grand_theatre", "blocks": Rect2i(8, 6, 1, 1)},
				{"type": "porte_cailhau", "blocks": Rect2i(10, 9, 1, 1)},
				{"type": "cite_du_vin", "blocks": Rect2i(11, 0, 1, 1)},
			],
			"spawn": Vector2(400.0, 480.0),
		},
		{
			"id": &"marseille", "name": "Marseille",
			"origin": Vector2(2000.0, 2500.0), "size": 1000.0,
			"pitch": 55.0, "street": 9.0, "ring": 18.0, "bridge_every": 99, "tree_every": 5,
			"stone": Color(0.87, 0.75, 0.58), "roof": Color(0.66, 0.38, 0.27), "roof_kind": "gable", "tint_var": 0.12,
			"style": "old_town", "sign": "MARSEILLE", "shutters": [Color(0.16, 0.3, 0.34), Color(0.3, 0.42, 0.36), Color(0.5, 0.56, 0.56), Color(0.24, 0.17, 0.12)],
			"districts": [[Rect2(293.0, 60.0, 230.0, 242.0), "Le Panier"], [Rect2(293.0, 302.0, 290.0, 101.0), "Vieux-Port"], [Rect2(293.0, 403.0, 230.0, 119.0), "Corniche"],
				[Rect2(583.0, 200.0, 160.0, 160.0), "La Canebière"], [Rect2(293.0, 0.0, 230.0, 60.0), "La Joliette"], [Rect2(700.0, 340.0, 300.0, 182.0), "Prado"], [Rect2(700.0, 0.0, 300.0, 250.0), "Belle de Mai"]],
			"zones": [{"rect": Rect2(700.0, 0.0, 300.0, 250.0), "style": "faubourg"}],
			# Rade à l'ouest, littoral au sud (Corniche), Vieux-Port ouvert vers l'ouest.
			"water": [Rect2(0.0, 0.0, 293.0, 522.0), Rect2(0.0, 522.0, 1000.0, 478.0), Rect2(293.0, 302.0, 220.0, 101.0)],
			"bridges": false,
			"landmarks": [
				{"type": "notre_dame_garde", "pos": Vector2(407.5, 462.5), "clear": Rect2(357.0, 412.0, 101.0, 101.0)},
				{"type": "fort_saint_jean", "pos": Vector2(325.0, 270.0), "clear": Rect2(302.0, 247.0, 46.0, 46.0)},
				{"type": "mucem", "pos": Vector2(325.0, 215.0), "clear": Rect2(302.0, 192.0, 46.0, 46.0)},
				{"type": "major", "pos": Vector2(352.5, 132.5), "clear": Rect2(302.0, 82.0, 101.0, 101.0)},
				{"type": "ombriere", "pos": Vector2(545.0, 352.5), "clear": Rect2(522.0, 302.0, 46.0, 101.0)},
				{"type": "velodrome", "pos": Vector2(792.5, 407.5), "clear": Rect2(742.0, 357.0, 101.0, 101.0)},
				{"type": "chateau_if", "pos": Vector2(130.0, 380.0)},
				{"type": "bateaux", "pos": Vector2(403.0, 352.5)},
				{"type": "cma_cgm", "blocks": Rect2i(5, 0, 1, 1)},
				{"type": "longchamp", "blocks": Rect2i(11, 1, 2, 1)},
				{"type": "cite_radieuse", "blocks": Rect2i(13, 8, 2, 1)},
			],
			"spawn": Vector2(450.0, 270.0),
		},
		{
			"id": &"lyon", "name": "Lyon",
			"origin": Vector2(2000.0, -500.0), "size": 1000.0,
			"pitch": 70.0, "street": 12.0, "ring": 24.0, "bridge_every": 2, "tree_every": 3,
			"stone": Color(0.86, 0.72, 0.57), "roof": Color(0.62, 0.36, 0.27), "roof_kind": "gable", "tint_var": 0.1,
			"style": "old_town", "sign": "LYON", "shutters": [Color(0.33, 0.3, 0.27), Color(0.4, 0.24, 0.18), Color(0.45, 0.45, 0.42)],
			"districts": [[Rect2(0.0, 0.0, 100.0, 1000.0), "Fourvière"], [Rect2(100.0, 0.0, 146.0, 1000.0), "Vieux Lyon"], [Rect2(304.0, 0.0, 292.0, 170.0), "Croix-Rousse"],
				[Rect2(304.0, 170.0, 292.0, 566.0), "Presqu'île"], [Rect2(304.0, 794.0, 292.0, 206.0), "Gerland"], [Rect2(724.0, 300.0, 276.0, 300.0), "La Part-Dieu"], [Rect2(724.0, 600.0, 276.0, 400.0), "La Guillotière"], [Rect2(724.0, 0.0, 276.0, 300.0), "Brotteaux"]],
			"zones": [
				{"rect": Rect2(304.0, 0.0, 292.0, 170.0), "style": "faubourg"}, # pentes de la Croix-Rousse
				{"rect": Rect2(304.0, 170.0, 420.0, 566.0), "style": "haussmann"}, # Presqu'île
				{"rect": Rect2(865.0, 500.0, 135.0, 500.0), "style": "grands_ensembles"},
				{"rect": Rect2(304.0, 794.0, 292.0, 206.0), "style": "industrial"}, # Gerland, la Mulatière
			],
			# Saône à l'ouest, Rhône à l'est ; ils se rejoignent au sud de la Presqu'île.
			"water": [Rect2(246.0, 0.0, 58.0, 794.0), Rect2(304.0, 736.0, 292.0, 58.0), Rect2(596.0, 0.0, 128.0, 1000.0)],
			"bridges": true,
			"landmarks": [
				{"type": "fourviere", "pos": Vector2(100.0, 380.0), "clear": Rect2(36.0, 316.0, 128.0, 128.0)},
				{"type": "saint_jean", "pos": Vector2(170.0, 485.0), "clear": Rect2(106.0, 456.0, 128.0, 58.0)},
				{"type": "bellecour", "pos": Vector2(450.0, 590.0), "clear": Rect2(386.0, 526.0, 128.0, 128.0)},
				{"type": "opera_lyon", "pos": Vector2(485.0, 205.0), "clear": Rect2(456.0, 176.0, 58.0, 58.0)},
				{"type": "confluences", "pos": Vector2(520.0, 695.0), "clear": Rect2(456.0, 666.0, 128.0, 58.0)},
				{"type": "part_dieu", "pos": Vector2(835.0, 415.0), "clear": Rect2(806.0, 386.0, 58.0, 58.0)},
				{"type": "incity", "pos": Vector2(835.0, 345.0), "clear": Rect2(806.0, 316.0, 58.0, 58.0)},
				{"type": "grande_roue", "pos": Vector2(484.0, 560.0)},
				{"type": "theatre_romain", "blocks": Rect2i(0, 6, 1, 1)},
			],
			"spawn": Vector2(400.0, 310.0),
		},
		# --- Banlieues : grille de 90 m ; îlot (i, j) = (35 + 90 i, 35 + 90 j), 78 m de côté -----------
		_suburb({
			"id": &"nantes_nord", "name": "Nantes Nord", "sign": "ORVAULT / ORVEZ", "origin": Vector2(-3500.0, -1500.0), "tree_every": 2,
			"stone": Color(0.93, 0.92, 0.88), "roof": Color(0.24, 0.26, 0.3), "tint_var": 0.05, "style": "pavillons",
			"shutters": [Color(0.2, 0.32, 0.45), Color(0.72, 0.72, 0.7), Color(0.33, 0.12, 0.12), Color(0.14, 0.26, 0.2)],
			"districts": [[Rect2(0.0, 0.0, 480.0, 1000.0), "Orvault"], [Rect2(480.0, 480.0, 280.0, 280.0), "Le Cardo"], [Rect2(660.0, 0.0, 340.0, 300.0), "La Beaujoire"],
				[Rect2(480.0, 0.0, 180.0, 480.0), "La Chapelle-sur-Erdre"], [Rect2(0.0, 755.0, 300.0, 245.0), "Atlantis"]],
			"zones": [{"rect": Rect2(480.0, 480.0, 280.0, 280.0), "style": "cite"}, {"rect": Rect2(0.0, 755.0, 200.0, 245.0), "style": "commerce"},
				{"rect": Rect2(300.0, 845.0, 270.0, 155.0), "style": "faubourg"}],
			"landmarks": [{"type": "stade", "blocks": Rect2i(7, 0, 2, 2), "size": Vector3(78.0, 22.0, 66.0), "color": Color(0.85, 0.72, 0.12)}],
			"boards": [[Vector2i(2, 3), "Lotissement des Ajoncs"], [Vector2i(6, 6), "Cité des Genêts"]],
			"spawn": Vector2(260.0, 400.0), # lotissement des Ajoncs : la maison des Kerjean
		}),
		_suburb({
			"id": &"saint_denis", "name": "Seine-Saint-Denis", "sign": "SAINT-DENIS", "origin": Vector2(1500.0, -4000.0), "tree_every": 2,
			"stone": Color(0.8, 0.76, 0.68), "roof": Color(0.6, 0.34, 0.25), "tint_var": 0.09, "style": "cite",
			"shutters": [Color(0.6, 0.6, 0.57), Color(0.24, 0.17, 0.12)],
			"districts": [[Rect2(0.0, 660.0, 480.0, 340.0), "Saint-Denis"], [Rect2(480.0, 660.0, 520.0, 340.0), "Aubervilliers"], [Rect2(0.0, 0.0, 480.0, 300.0), "Stains"],
				[Rect2(480.0, 0.0, 520.0, 300.0), "Aulnay-sous-Bois"], [Rect2(0.0, 300.0, 480.0, 360.0), "La Courneuve"], [Rect2(480.0, 300.0, 520.0, 360.0), "Bobigny"]],
			"zones": [{"rect": Rect2(300.0, 755.0, 360.0, 245.0), "style": "faubourg"}, {"rect": Rect2(750.0, 0.0, 250.0, 390.0), "style": "pavillons"},
				{"rect": Rect2(750.0, 755.0, 250.0, 245.0), "style": "industrial"}, {"rect": Rect2(480.0, 0.0, 180.0, 120.0), "style": "commerce"}],
			"landmarks": [{"type": "stade_de_france", "blocks": Rect2i(0, 7, 3, 3)}, {"type": "basilique", "blocks": Rect2i(4, 8, 1, 1)}],
			"boards": [[Vector2i(4, 4), "Cité des Tilleuls"], [Vector2i(1, 1), "Résidence Joliot-Curie"]],
			"spawn": Vector2(440.0, 480.0), # cité des Tilleuls : l'immeuble des Diarra
		}),
		_suburb({
			"id": &"merignac", "name": "Bordeaux Ouest", "sign": "MÉRIGNAC", "origin": Vector2(-4000.0, 1500.0), "tree_every": 2,
			"stone": Color(0.9, 0.84, 0.7), "roof": Color(0.62, 0.36, 0.26), "tint_var": 0.05, "style": "pavillons", "pools": true,
			"shutters": [Color(0.42, 0.2, 0.12), Color(0.7, 0.7, 0.66), Color(0.24, 0.32, 0.26)],
			"districts": [[Rect2(0.0, 0.0, 1000.0, 480.0), "Mérignac"], [Rect2(0.0, 480.0, 1000.0, 520.0), "Pessac"]],
			"zones": [{"rect": Rect2(480.0, 660.0, 270.0, 180.0), "style": "cite"}, {"rect": Rect2(660.0, 0.0, 340.0, 120.0), "style": "commerce"}, {"rect": Rect2(755.0, 390.0, 245.0, 180.0), "style": "faubourg"}],
			"landmarks": [],
			"boards": [[Vector2i(6, 7), "Cité des Pins"]],
			"spawn": Vector2(500.0, 480.0),
		}),
		_suburb({
			"id": &"marseille_nord", "name": "Quartiers Nord", "sign": "MARSEILLE 15e", "origin": Vector2(2000.0, 1500.0), "tree_every": 3,
			"stone": Color(0.88, 0.78, 0.62), "roof": Color(0.66, 0.38, 0.27), "tint_var": 0.1, "style": "cite", "pools": true,
			"shutters": [Color(0.16, 0.3, 0.34), Color(0.3, 0.42, 0.36), Color(0.5, 0.56, 0.56)],
			"districts": [[Rect2(0.0, 480.0, 400.0, 520.0), "L'Estaque"], [Rect2(400.0, 300.0, 350.0, 360.0), "Saint-Antoine"], [Rect2(750.0, 0.0, 250.0, 480.0), "Saint-Joseph"],
				[Rect2(0.0, 0.0, 400.0, 480.0), "Grand Littoral"], [Rect2(400.0, 0.0, 350.0, 300.0), "Saint-Louis"], [Rect2(400.0, 660.0, 600.0, 340.0), "Saint-Mauront"]],
			"zones": [{"rect": Rect2(293.0, 480.0, 100.0, 520.0), "style": "industrial"}, {"rect": Rect2(0.0, 0.0, 200.0, 300.0), "style": "commerce"},
				{"rect": Rect2(750.0, 0.0, 250.0, 480.0), "style": "pavillons"}, {"rect": Rect2(570.0, 755.0, 430.0, 245.0), "style": "faubourg"}],
			"water": [Rect2(0.0, 665.0, 293.0, 335.0)], # bassins du port, prolongés par la rade au sud
			"landmarks": [
				{"type": "titan_crane", "blocks": Rect2i(3, 7, 1, 1), "rot": 1.7, "color": Color(0.5, 0.1, 0.08)},
				{"type": "titan_crane", "blocks": Rect2i(3, 9, 1, 1), "rot": 1.4, "color": Color(0.1, 0.24, 0.42)}],
			"boards": [[Vector2i(5, 4), "Cité des Cigales"]],
			"spawn": Vector2(530.0, 480.0), # cité des Cigales : l'immeuble des Belkacem
		}),
		_suburb({
			"id": &"lyon_est", "name": "Lyon Est", "sign": "VAULX-EN-VELIN", "origin": Vector2(3000.0, -500.0), "tree_every": 2,
			"stone": Color(0.86, 0.74, 0.62), "roof": Color(0.62, 0.36, 0.27), "tint_var": 0.09, "style": "cite",
			"shutters": [Color(0.4, 0.24, 0.18), Color(0.6, 0.6, 0.56)],
			"districts": [[Rect2(0.0, 0.0, 480.0, 390.0), "Vaulx-en-Velin"], [Rect2(480.0, 0.0, 520.0, 390.0), "Décines"], [Rect2(0.0, 390.0, 1000.0, 270.0), "Bron"], [Rect2(0.0, 660.0, 1000.0, 340.0), "Vénissieux"]],
			"zones": [{"rect": Rect2(0.0, 390.0, 1000.0, 270.0), "style": "pavillons"}, {"rect": Rect2(480.0, 210.0, 270.0, 180.0), "style": "faubourg"}, {"rect": Rect2(0.0, 845.0, 200.0, 155.0), "style": "commerce"},
				{"rect": Rect2(750.0, 755.0, 250.0, 245.0), "style": "industrial"}],
			"landmarks": [{"type": "stade", "blocks": Rect2i(7, 0, 3, 2), "size": Vector3(118.0, 34.0, 74.0), "color": Color(0.92, 0.92, 0.94)}],
			"boards": [[Vector2i(3, 2), "Cité du Mas"], [Vector2i(3, 8), "Les Coteaux"]],
			"spawn": Vector2(350.0, 300.0),
		}),
	]


## Valeurs communes aux banlieues, complétées par `own`.
static func _suburb(own: Dictionary) -> Dictionary:
	return own.merged({"size": 1000.0, "pitch": 90.0, "street": 12.0, "ring": 23.0, "bridge_every": 99, "bridges": false, "roof_kind": "gable", "water": []})

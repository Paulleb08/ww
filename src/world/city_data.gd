class_name CityData
## Profils des cinq villes. Coordonnées locales en mètres depuis le coin nord-ouest de la tuile
## (x vers l'est, z vers le sud). La géographie réelle est compressée mais respectée :
## fleuves, côtes et monuments sont à leur place relative.
##
## Grille : rue k de street_x(k) = ring + k·pitch à +street ; îlot (i, j) entre deux rues.
## Les rectangles d'eau et d'esplanades ci-dessous sont calés sur cette grille.


static func profiles() -> Array[Dictionary]:
	return [
		{
			"id": &"nantes", "name": "Nantes",
			"origin": Vector2(-3500.0, -500.0), "size": 1000.0,
			"pitch": 70.0, "street": 12.0, "ring": 24.0, "bridge_every": 3, "tree_every": 4,
			"stone": Color(0.87, 0.85, 0.78), "roof": Color(0.24, 0.26, 0.3), "roof_kind": "gable", "tint_var": 0.04,
			"style": "old_town",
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
			],
			"spawn": Vector2(500.0, 660.0), # Île de Nantes : l'atelier de Loïc
		},
		{
			"id": &"paris", "name": "Paris",
			"origin": Vector2(1000.0, -3000.0), "size": 1500.0,
			"pitch": 85.0, "street": 14.0, "ring": 40.0, "bridge_every": 1, "tree_every": 3,
			"stone": Color(0.83, 0.77, 0.65), "roof": Color(0.34, 0.36, 0.41), "roof_kind": "mansard", "tint_var": 0.04,
			"style": "haussmann", "morris": true,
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
			],
			"spawn": Vector2(650.0, 800.0),
		},
		{
			"id": &"bordeaux", "name": "Bordeaux",
			"origin": Vector2(-3000.0, 1500.0), "size": 1000.0,
			"pitch": 65.0, "street": 11.0, "ring": 24.0, "bridge_every": 3, "tree_every": 3,
			"stone": Color(0.9, 0.82, 0.64), "roof": Color(0.6, 0.34, 0.25), "roof_kind": "gable", "tint_var": 0.04,
			"style": "old_town",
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
			],
			"spawn": Vector2(400.0, 480.0),
		},
		{
			"id": &"marseille", "name": "Marseille",
			"origin": Vector2(2000.0, 2500.0), "size": 1000.0,
			"pitch": 55.0, "street": 9.0, "ring": 18.0, "bridge_every": 99, "tree_every": 5,
			"stone": Color(0.87, 0.75, 0.58), "roof": Color(0.66, 0.38, 0.27), "roof_kind": "gable", "tint_var": 0.12,
			"style": "old_town",
			"zones": [{"rect": Rect2(700.0, 0.0, 300.0, 250.0), "style": "grands_ensembles"}], # quartiers nord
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
			],
			"spawn": Vector2(450.0, 270.0),
		},
		{
			"id": &"lyon", "name": "Lyon",
			"origin": Vector2(2000.0, -500.0), "size": 1000.0,
			"pitch": 70.0, "street": 12.0, "ring": 24.0, "bridge_every": 2, "tree_every": 3,
			"stone": Color(0.86, 0.72, 0.57), "roof": Color(0.62, 0.36, 0.27), "roof_kind": "gable", "tint_var": 0.1,
			"style": "old_town",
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
			],
			"spawn": Vector2(400.0, 310.0),
		},
	]

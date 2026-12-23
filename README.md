# HEXAGONE : DE LA LOIRE À LA SEINE

Action-aventure 3D en monde ouvert (Godot 4.3+, GDScript typé strict). Aucun asset externe : modèles, textures, sons et villes sont tous produits par le code du projet (`tools/` pour les modèles et textures, le jeu pour le reste).

## Contenu : 3 héros, 5 villes et leurs banlieues, 30 missions, 5 types de boulots, build macOS

- `src/core/` : scène principale, `GameInput` (InputMap clavier + manette Xbox, retour haptique), `ProcMesh` (primitives procédurales)
- `src/characters/` : corps humain skinné, habillage, animation et ragdoll (`human_body.gd`)
- `src/player/` : les trois héros (`heroes.gd`), déplacement et tir à pied (`player.gd`) + caméra 3e personne (`camera_rig.gd`)
- `src/vehicles/` : berline, citadine, SUV et utilitaire à physique lourde (`vehicle.gd`)
- `src/world/` : carte de France stylisée (`world.gd`), générateur de villes (`city_generator.gd` + `city_data.gd`), îlots de banlieue (`suburbs.gd`), monuments (`landmarks.gd`), cycle jour/nuit et pluie (`day_night.gd`), shaders PBR (`shaders/`)
- `src/ai/` : conducteurs PNJ (`ai_driver.gd`), passants et agents avec ragdoll (`pedestrian.gd`), gestion du trafic (`traffic.gd`), police et étoiles (`police.gd`)
- `src/audio/` : radio procédurale (`radio.gd`), moteur (`engine_audio.gd`), bruitages tir, choc, impact et sirène deux-tons (`sfx.gd`)
- `src/missions/` : histoire et boulots annexes (`mission_data.gd`), déroulement, récompenses et sauvegarde (`missions.gd`)
- `src/ui/` : HUD (`hud.gd`), radar (`radar.gd`), téléphone (`phone.gd`), changement de personnage (`switcher.gd`), écran titre et menu pause (`game_menu.gd`)
- `assets/` : modèles et textures générés par `tools/` (Blender en Python)
- `scripts/build_dmg.sh` : auto-test, export et image disque macOS

## Le monde

Cinq villes et leurs banlieues, reliées par autoroutes (A11, A83, A10, A6, A7, A62-A9), campagne en patchwork, calanques et mer au sud. Panneaux d'entrée de ville, noms de quartiers à l'écran.

| Ville | Géographie | Monuments |
|---|---|---|
| **Nantes** | Loire en deux bras autour de l'île, ligne verte au sol | Grand éléphant et nefs, tour LU, Hangar à bananes et anneaux, grues Titan, château des ducs, cathédrale, tour Bretagne |
| **Paris** | Seine, île de la Cité, immeubles haussmanniens, bouches de métro, kiosques, colonnes Morris | Tour Eiffel, Arc de triomphe, Sacré-Cœur, Louvre, Notre-Dame, tour Montparnasse, Opéra Garnier, Concorde, Invalides, Panthéon, Centre Pompidou, cabaret au moulin rouge, Grande Arche et tours de La Défense |
| **Bordeaux** | Croissant de la Garonne, entrepôts des Chartrons | Place de la Bourse et miroir d'eau, Girondins, pont Chaban-Delmas, cathédrale, Grosse Cloche, Grand Théâtre, porte Cailhau, Cité du Vin |
| **Marseille** | Côte, Vieux-Port rempli de voiliers et de pointus | Notre-Dame-de-la-Garde, fort Saint-Jean, Mucem, la Major, Ombrière, Vélodrome, château d'If, tour CMA CGM, palais Longchamp, Cité radieuse |
| **Lyon** | Presqu'île entre Saône et Rhône, pentes de la Croix-Rousse | Fourvière, cathédrale Saint-Jean, théâtres romains, Bellecour et sa grande roue, Opéra, Confluences, tour Part-Dieu, tour Incity |

| Banlieue | Quartiers | Repères |
|---|---|---|
| **Nantes Nord** | Pavillons d'Orvault et de La Chapelle-sur-Erdre, cité des Genêts, zone commerciale | Lotissement des Ajoncs (Loïc), stade |
| **Seine-Saint-Denis** | Barres et tours de La Courneuve, Bobigny, Stains, faubourg de Saint-Denis, pavillons d'Aulnay | Cité des Tilleuls (Moussa), Stade de France, basilique |
| **Bordeaux Ouest** | Pavillons à piscine de Mérignac et Pessac, cité des Pins | Zone commerciale |
| **Quartiers Nord** | Grands ensembles, L'Estaque, pavillons de Saint-Joseph, bassins du port | Cité des Cigales (Yanis), grues du port |
| **Lyon Est** | Vaulx-en-Velin, Vénissieux, pavillons de Bron, Décines | Cité du Mas, grand stade |

Dans les cités : barres et tours à loggias, linge, paraboles, halls, city-stades, aires de jeux, parkings, et des habitants qui discutent au pied des immeubles. Les noms des cités et du lotissement sont inventés.

Rues à feux synchronisés (cycle de 30 s), trottoirs, lampadaires au sodium, arbres, ponts et quais. Fenêtres éclairées la nuit, chaussée mouillée et flaques réfléchissantes (SSR) sous la pluie, adhérence des voitures réduite à 0,65.

## Vie en ville

- **Trafic** : jusqu'à 12 voitures PNJ autour du joueur, qui roulent à droite, s'arrêtent aux feux rouges et contournent les fleuves par les ponts. Jusqu'à 24 passants marchent sur les trottoirs et fuient en entendant des coups de feu. Un piéton touché passe en ragdoll (11 corps articulés).
- **Recherche** : chaque délit (tirs, agression, vol de voiture, meurtre, agression ou meurtre d'agent) ajoute de la chaleur, qui fixe le nombre d'étoiles :

| ★ | Unité | Voitures | Comportement |
|---|---|---|---|
| 1 | Police municipale | 2 | Interpellation au contact |
| 2 | Police nationale | 3 | Tir à vue |
| 3 | BAC | 3 | Tir plus précis |
| 4 | BRI | 4 | Plus de dégâts |
| 5 | GIGN | 5 | Le plus précis et le plus résistant |

  Les voitures de patrouille (gyrophare, sirène) arrivent hors champ, prennent le joueur en chasse et déposent deux agents. Pour semer la police, sortez de la zone de recherche (40 m + 30 m par étoile autour de la dernière position connue), puis restez hors de vue 6 s + 2 s par étoile. Le joueur arrêté (« INTERPELLÉ ») ou tué (« HOSPITALISÉ ») réapparaît au départ de la ville, avis de recherche levé.
- **Santé** : 100 PV ; le gilet absorbe jusqu'à 70 % des dégâts.
- **Radio** (X en voiture) : Loire FM (électro-pop), Radio Seine (jazz manouche), Garonne Rock, Massilia Hip-Hop, puis coupé. Une station au hasard s'allume en montant dans une voiture.

## Histoire et missions

Trois héros jouables, trois quartiers, un même ennemi : le promoteur Valmont, qui veut raser la cité des Tilleuls, celle des Cigales et le lotissement des Ajoncs, avec l'aide du commissaire Delorme.

- **Moussa Diarra**, ancien boxeur et chauffeur de nuit, cité des Tilleuls (Seine-Saint-Denis)
- **Yanis Belkacem**, magasinier du port et pilote hors pair, cité des Cigales (quartiers nord de Marseille)
- **Loïc Kerjean**, soudeur de retour des chantiers de Saint-Nazaire, lotissement des Ajoncs (Orvault)

**Changer de personnage** : maintenir croix bas (ou Tab), choisir au stick droit (ou à la souris), relâcher. La caméra monte au-dessus de la carte et redescend sur l'autre héros. Chacun a son argent, ses armes et sa voiture ; ceux qu'on ne joue pas se promènent dans leur quartier et, au bout de quelques minutes, sont retrouvés ailleurs. Impossible en étant recherché ou en mission, sauf quand la mission elle-même passe d'un héros à l'autre.

Une balise jaune (et un point jaune sur le radar) marque la prochaine mission du héros joué. Un acte s'ouvre quand les trois ont fini le précédent.

| Acte | Héros | Mission | Contact | Départ |
|---|---|---|---|---|
| 1 | Moussa | Les Tilleuls | Awa Diarra | Seine-Saint-Denis |
| 1 | Moussa | Loyer de la peur | Awa Diarra | Seine-Saint-Denis |
| 1 | Moussa | Livraison 93 | Awa Diarra | Seine-Saint-Denis |
| 1 | Moussa | La salle de boxe | Awa Diarra | Seine-Saint-Denis |
| 1 | Yanis | Les Cigales | Karim Benali | Quartiers Nord |
| 1 | Yanis | La Corniche | Karim Benali | Marseille |
| 1 | Yanis | Le Panier | Karim Benali | Marseille |
| 1 | Yanis | Le Gros Marcel | Karim Benali | Marseille |
| 1 | Loïc | Retour au pays | Erwan | Nantes Nord |
| 1 | Loïc | Les frères Morvan | Erwan | Nantes |
| 1 | Loïc | Livraison express | Erwan | Nantes |
| 1 | Loïc | Avis d'expropriation | Maman | Nantes Nord |
| 2 | Moussa | A6 de nuit | Inès Vautrin | Seine-Saint-Denis |
| 2 | Yanis | Autoroute du soleil | Karim Benali | Quartiers Nord |
| 2 | Loïc | La route des vins | Sandrine Lafitte | Nantes |
| 2 | Loïc | Les Chartrons | Sandrine Lafitte | Bordeaux |
| 2 | Loïc | De l'Atlantique au Rhône | Sandrine Lafitte | Bordeaux Ouest |
| 3 | Les trois | Trois inconnus | Inès Vautrin | Lyon |
| 3 | Les trois | Le Crayon | Inès Vautrin | Lyon |
| 3 | Les trois | Les traboules | Inès Vautrin | Lyon |
| 3 | Les trois | Nuit des quais | Inès Vautrin | Lyon |
| 3 | Les trois | Le fourgon | Inès Vautrin | Lyon Est |
| 4 | Moussa | Les Tilleuls ne tomberont pas | Awa Diarra | Seine-Saint-Denis |
| 4 | Yanis | Nuit blanche aux Cigales | Karim Benali | Quartiers Nord |
| 4 | Loïc | Terre brûlée | Sandrine Lafitte | Bordeaux |
| 4 | Loïc | La rue des Ajoncs | Maman | Nantes Nord |
| 5 | Les trois | Flic ripou | Commissaire Delorme | Paris |
| 5 | Les trois | Montmartre | Inès Vautrin | Paris |
| 5 | Les trois | Édition spéciale | Inès Vautrin | Paris |
| 5 | Les trois | Dernière tournée | Inès Vautrin | Paris |

Une mission échoue si le héros meurt ou est arrêté, si le véhicule de mission est détruit, si la cible s'enfuit (250 m de plus qu'au départ) ou si le chrono tombe à zéro. Il suffit de revenir dans la balise pour recommencer. Chaque réussite rapporte de l'argent (à chacun pour une mission commune), envoie un SMS au téléphone et sauvegarde la partie. L'hôpital et la caution coûtent 10 % de l'argent.

**Boulots annexes** (téléphone → Boulots, en ville, après une première mission) : *course de rue* (5 points de contrôle), *livraison* (colis à récupérer puis livrer contre la montre), *contrat* (une cible et ses deux gardes du corps), *vol sur commande* (voler une voiture, semer la police, livrer), *cavale* (tenir 75 s à 3 ★). Les points sont tirés au hasard sur les carrefours praticables de la ville.

**Téléphone** (croix haut, à pied) : Contacts (le contact de la prochaine mission indique où le retrouver), Messages, Boulots, Sauvegarder. Tant qu'il est ouvert, le héros marche mais A, B et X servent au téléphone.

**HUD** : radar orienté comme la caméra (rues, eau, autoroutes, balises, autres héros à leur couleur ; il dézoome en voiture), anneau santé (vert) et gilet (bleu) autour du radar, argent et arme en haut à droite, étoiles dessous, objectif et sous-titres en bas, chrono en haut.

**Menus** : écran titre (Nouvelle partie, Continuer, Quitter) et pause sur Start ou Échap (Reprendre, Missions, Vibrations, Volume, Sauvegarder, Quitter). Ils se pilotent entièrement à la manette : croix ou stick pour se déplacer, A pour valider, B pour revenir. La sauvegarde est écrite dans `user://hexagone_save.json`, soit `~/Library/Application Support/Godot/app_userdata/Hexagone/` sur Mac.

## Télécharger (Mac Apple Silicon)

[`Hexagone_GTA.dmg.zip`](Hexagone_GTA.dmg.zip) (104 Mo) : double-cliquer pour obtenir `Hexagone_GTA.dmg` (217 Mo), l'ouvrir et glisser Hexagone sur Applications (voir *Installation sur Mac* ci-dessous).

## Build macOS (.dmg)

```bash
scripts/build_dmg.sh
```

Le script lance l'auto-test, puis exporte l'application (Apple Silicon, signée ad hoc), la renomme `Hexagone.app` et crée `Hexagone_GTA.dmg` avec un raccourci vers `/Applications`. Il faut :
- Godot 4.3 ou plus, détecté automatiquement ou indiqué par `GODOT=/Applications/Godot.app/Contents/MacOS/Godot` ;
- ses modèles d'export : dans l'éditeur, *Éditeur → Gérer les modèles d'export*.

`--skip-tests` saute l'auto-test. Sous Linux (sans `hdiutil`), l'image est un hybride ISO/HFS+ non compressé produit par `xorriso` (`apt install xorriso`), et l'application est signée ad hoc en SHA-256 par `scripts/sign_adhoc.py` (la signature de l'export Godot sous Linux est refusée par macOS : « endommagé »).

**Installation sur Mac** : ouvrir `Hexagone_GTA.dmg` et glisser `Hexagone` sur `Applications`. L'application est signée ad hoc mais pas notariée. Au premier lancement, macOS la bloque :
- macOS 14 et antérieur : *clic droit → Ouvrir*, puis *Ouvrir* ;
- macOS 15 et ultérieur : tenter de l'ouvrir une fois, puis *Réglages Système → Confidentialité et sécurité → Ouvrir quand même* ;
- si macOS la bloque encore : `xattr -dr com.apple.quarantine /Applications/Hexagone.app` dans le Terminal.

## Lancer

Ouvrir `project.godot` dans Godot 4.3 ou plus, puis F5. Auto-test headless. La première commande met à jour le cache des classes, nécessaire après un clone ou un ajout de script :

```bash
godot --headless --path . --editor --quit
godot --headless --path . res://tests/selftest.tscn
```

`PART=monde` ou `PART=missions` devant la seconde commande n'en lance qu'une moitié (à exécuter en parallèle).

## Contrôles

Les touches clavier sont physiques : ZQSD sur un clavier AZERTY.

| Action | Manette Xbox | Clavier / souris |
|---|---|---|
| **À pied** | | |
| Se déplacer (analogique : marche/course) | Stick gauche | ZQSD |
| Caméra / recentrer | Stick droit / R3 | Souris / clic molette |
| Viser à l'épaule / tirer | LT / RT | Clic droit / clic gauche |
| Sprint, franchir un muret | A | Maj ou Espace |
| Se mettre à couvert (face au mur) | B | E |
| Recharger | X | R |
| Arme suivante / précédente | Croix → / ← | Molette |
| Téléphone (ouvrir, naviguer) / valider / retour | Croix ↑ ↓ / A / B | ↑ ↓ / Entrée / Retour arrière |
| Entrer / sortir d'un véhicule | Y | F |
| Changer de personnage (maintenir) | Croix ↓ | Tab |
| **En véhicule** | | |
| Accélérer / freiner, marche arrière à l'arrêt | RT / LT (analogiques) | Z / S |
| Diriger (deadzone 0.12, courbe ^1.6) | Stick gauche | Q / D |
| Frein à main | A | Espace |
| Caméra cinématique | B | C |
| Radio suivante / coupée | X | R |

Start ou Échap : menu pause.

Touches de debug : **F6** pluie on/off, **F7** +1 heure, **F8** téléportation vers la ville suivante.

## Notes techniques

- **Physique** : `physics/3d/physics_engine="Jolt Physics"`. Jolt est intégré à partir de Godot 4.4. Sous 4.3, Godot repasse sans erreur sur GodotPhysics.
- **Metal** : sur Apple Silicon, Godot 4.4+ propose un pilote Metal natif (Paramètres du projet → Rendering → Rendering Device → Driver.macos). Godot 4.3 passe par Vulkan/MoltenVK.
- **Véhicule** : 1 450 kg, propulsion, boîte auto 5 rapports avec coupure de couple et vibration au passage, direction qui se durcit avec la vitesse, adhérence `grip` (1.0 sur sec, 0.65 sur mouillé, pilotée par la météo). Dégâts localisés : carrosserie enfoncée au point d'impact, choc avant = perte de puissance et fumée, choc latéral violent ou balle dans une roue = crevaison.
- **Couches de collision** : 1 = monde et joueur, 2 = véhicules, 4 = passants, 8 = ragdolls. Les passants ne bloquent pas les voitures : un choc est détecté par proximité dans la boîte locale du véhicule.
- **Rendu réaliste** : ciel procédural (soleil, lune, étoiles, nuages), tonemapping ACES, SSAO + SSIL, SSR, brouillard volumétrique, profondeur de champ lointaine. Menu pause → **Graphismes** : Bas (FSR 0,75, sans SSAO/SSR), Moyen, Élevé (défaut, + SSIL et profondeur de champ), Ultra (+ SDFGI, illumination globale temps réel, coûteux).
- **Modèles** (`tools/*.py`, Blender en module Python : `pip install bpy scikit-image scipy pillow`) : `cars.py` (4 voitures, ~20 000 triangles chacune avec habitacle, optiques et roues, plus une version lointaine), `people.py` (homme et femme skinnés, coiffures et tenues), `props.py` (mobilier urbain, balcons, corniches, encadrements, lucarnes, arbres), `textures.py` (18 matières avec relief, occlusion et rugosité, enseignes et affiches). Relancer un générateur n'est utile que pour modifier ses modèles.
- **Façades** : baies creusées et pièces visibles derrière les vitres calculées dans `facade.gdshader` ; encadrements, garde-corps et portes sont de vrais modèles, affichés de près seulement.
- **Coût d'affichage** : 5 à 9 millions de triangles et 2 000 à 3 700 appels de dessin par image dans Paris, ombres comprises. Si le Mac peine, baisser Graphismes dans le menu pause.
- **Audio** : tout est synthétisé au lancement (`AudioStreamGenerator` pour la radio et le moteur, `AudioStreamWAV` pour les bruitages).

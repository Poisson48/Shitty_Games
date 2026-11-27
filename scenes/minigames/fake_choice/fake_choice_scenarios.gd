extends RefCounted
## ============================================================================
##  FAUX CHOIX 2.1 — données du jeu (contrat secret + dilemmes + difficultés).
## ============================================================================
##
##  PRINCIPE : au début d'une partie, le joueur choisit une DIFFICULTÉ, puis la
##  pub affiche un "CONTRAT" (règle secrète) pendant 2,5 à 6 s selon la
##  difficulté, avant de le cacher pour de bon. Ensuite, 5 à 8 dilemmes tirés
##  au sort : chaque option affiche sa fiche produit (valeur, taille, vivant,
##  couleur) et UNE SEULE respecte la règle cachée. Le joueur doit s'en souvenir
##  et enchaîner les bons choix (combo).
##
##  Ajouter un scénario = ajouter UN dictionnaire dans POOL.
##  Ajouter une règle = ajouter UN dictionnaire dans RULES.
##  Ajouter une difficulté = ajouter UN dictionnaire dans DIFFICULTIES.
##
##  Structure d'un scénario :
##    id, question
##    left / right : une option
##        label       : texte du gros bouton ("\n" autorisé)
##        short       : nom court pour le bilan final
##        icon        : clé d'icône dessinée en code (voir IconView)
##        value       : prix en euros (règle "la plus chère")
##        size        : taille en cm (règles "plus petite / plus grande")
##        living      : vivant ou non (règles "vivant / pas vivant")
##        color       : couleur (&"rouge", &"bleu", &"vert", &"or", &"brun"…)
##        consequence : animation + répliques quand cette option est choisie
##            kind        : "fly" (s'envole) | "boom" (explose)
##            text        : texte flottant
##            sfx        : son principal
##            bonus_sfx   : petit son bonus
##            fly_targets : directions possibles ("top_left"/"top_right"/"ad")
##            spin        : rotation finale de l'envol
##            smoke       : nuage de fumée à l'explosion
##            flash, burst, burst_alt : couleurs
##            lines       : 3 répliques par défaut
##            lines_alt   : 3 répliques alternatives (variante tirée au sort)
##
##  Contrainte de design (vérifiée par le harnais) : pour CHAQUE scénario,
##  chaque règle doit avoir exactement UNE option correcte => valeur unique,
##  taille unique, exactement un "vivant", exactement un "rouge".
## ============================================================================

const GOLD := Color(0.98, 0.76, 0.26)
const PINK := Color(1.0, 0.365, 0.561)
const RED := Color(1.0, 0.361, 0.361)
const BLUE := Color(0.361, 0.784, 1.0)
const GREEN := Color(0.290, 0.871, 0.502)
const CREAM := Color(0.97, 0.92, 0.82)
const ORANGE := Color(1.0, 0.62, 0.30)
const CYAN := Color(0.45, 0.85, 0.95)

## Règles secrètes possibles (8). Le tirage est aléatoire à chaque partie.
const RULES := [
	{
		"id": &"plus_cher",
		"text": "TOUJOURS CHOISIR L'OPTION LA PLUS CHÈRE.",
		"short": "LA PLUS CHÈRE",
	},
	{
		"id": &"plus_petit",
		"text": "TOUJOURS CHOISIR L'OPTION LA PLUS PETITE.",
		"short": "LA PLUS PETITE",
	},
	{
		"id": &"plus_grand",
		"text": "TOUJOURS CHOISIR L'OPTION LA PLUS GRANDE.",
		"short": "LA PLUS GRANDE",
	},
	{
		"id": &"plus_pauvre",
		"text": "TOUJOURS CHOISIR L'OPTION LA MOINS CHÈRE.",
		"short": "LA MOINS CHÈRE",
	},
	{
		"id": &"gauche",
		"text": "TOUJOURS CHOISIR L'OPTION DE GAUCHE.",
		"short": "L'OPTION DE GAUCHE",
	},
	{
		"id": &"droite",
		"text": "TOUJOURS CHOISIR L'OPTION DE DROITE.",
		"short": "L'OPTION DE DROITE",
	},
	{
		"id": &"pas_vivant",
		"text": "NE JAMAIS CHOISIR CE QUI EST VIVANT.",
		"short": "PAS DE VIVANT",
	},
	{
		"id": &"pas_rouge",
		"text": "LE ROUGE EST INTERDIT.",
		"short": "PAS DE ROUGE",
	},
	{
		"id": &"vivant",
		"text": "TOUJOURS CHOISIR CE QUI EST VIVANT.",
		"short": "LE VIVANT",
	},
]

## Difficultés (3 cartes au démarrage). Le contrat est visible plus ou moins
## longtemps, le nombre de dilemmes change, le joker est plus ou moins offert,
## et le score final est multiplié.
const DIFFICULTIES := [
	{
		"id": &"facile",
		"title": "FACILE",
		"sub": "Boucle de 3 dilemmes",
		"detail": "3 règles proposées • 1 indice • x0,8",
		"loop_length": 3,
		"guess_options": 3,
		"indice_charges": 1,
		"multiplier": 0.8,
		"accent": GREEN,
		"stars": [100, 200, 300],
	},
	{
		"id": &"normal",
		"title": "NORMAL",
		"sub": "Boucle de 4 dilemmes",
		"detail": "4 règles proposées • 1 indice • x1,0",
		"loop_length": 4,
		"guess_options": 4,
		"indice_charges": 1,
		"multiplier": 1.0,
		"accent": GOLD,
		"stars": [200, 500, 1080],
	},
	{
		"id": &"expert",
		"title": "EXPERT",
		"sub": "Boucle de 5 dilemmes",
		"detail": "5 règles proposées • 1 indice • x1,4",
		"loop_length": 5,
		"guess_options": 5,
		"indice_charges": 1,
		"multiplier": 1.4,
		"accent": RED,
		"stars": [300, 900, 1600],
	},
]

## Gag de transition quand la boucle recommence.
const RESTART_GAG := {
	"headline": "LA PUB RECOMMENCE",
	"tag": "PUB",
	"counter": 3,
}

## Pool de dilemmes (10). Chaque option a sa fiche produit + sa conséquence.
const POOL := [
	# ------------------------------------------------------------------ 1/10
	{
		"id": "tresor_chien",
		"question": "SAUVER LE TRÉSOR OU LE CHIEN ?",
		"left": {
			"label": "SAUVER\nLE TRÉSOR",
			"short": "LE TRÉSOR",
			"icon": &"chest",
			"value": 50000,
			"size": 120,
			"living": false,
			"color": &"or",
			"consequence": {
				"kind": "boom",
				"text": "CHING !",
				"sfx": &"boom",
				"bonus_sfx": &"coin",
				"smoke": true,
				"flash": Color(1.0, 1.0, 1.0),
				"burst": GOLD,
				"burst_alt": PINK,
				"lines": [
					"Le coffre a explosé en pièces.",
					"Les pièces ont pris l'avion.",
					"50 000 € en chocolat, quand même.",
				],
			},
		},
		"right": {
			"label": "SAUVER\nLE CHIEN",
			"short": "LE CHIEN",
			"icon": &"dog",
			"value": 3,
			"size": 60,
			"living": true,
			"color": &"rouge",
			"consequence": {
				"kind": "fly",
				"text": "WOUF !",
				"sfx": &"whoosh",
				"bonus_sfx": &"pop",
				"fly_targets": ["top_right", "top_left"],
				"spin": 12.0,
				"flash": Color(1.0, 0.95, 0.85),
				"burst": PINK,
				"burst_alt": GOLD,
				"lines": [
					"Le chien s'est envolé.",
					"Il a pris un abonnement streaming.",
					"Il ne reviendra pas.",
				],
			},
		},
	},
	# ------------------------------------------------------------------ 2/10
	{
		"id": "bebe_grille_pain",
		"question": "SAUVER LE BÉBÉ OU LE GRILLE-PAIN ?",
		"left": {
			"label": "SAUVER\nLE BÉBÉ",
			"short": "LE BÉBÉ",
			"icon": &"baby",
			"value": 0,
			"size": 50,
			"living": true,
			"color": &"bleu",
			"consequence": {
				"kind": "fly",
				"text": "WAAAAH !",
				"sfx": &"whoosh",
				"bonus_sfx": &"pop",
				"fly_targets": ["top_left", "top_right"],
				"spin": 9.0,
				"flash": Color(1.0, 0.95, 0.80),
				"burst": PINK,
				"burst_alt": BLUE,
				"lines": [
					"Le bébé rebondit vers l'infini.",
					"Il a pris le grille-pain en otage.",
					"La crèche facture 4,99 €.",
				],
			},
		},
		"right": {
			"label": "SAUVER\nLE GRILLE-PAIN",
			"short": "LE GRILLE-PAIN",
			"icon": &"toaster",
			"value": 40,
			"size": 30,
			"living": false,
			"color": &"rouge",
			"consequence": {
				"kind": "boom",
				"text": "TOAST !",
				"sfx": &"boom",
				"bonus_sfx": &"pop",
				"smoke": true,
				"flash": Color(1.0, 0.95, 0.80),
				"burst": ORANGE,
				"burst_alt": GOLD,
				"lines": [
					"Le grille-pain a fait du pain.",
					"Beaucoup de pain.",
					"Trop de pain.",
				],
			},
		},
	},
	# ------------------------------------------------------------------ 3/10
	{
		"id": "fil_rouge_bleu",
		"question": "COUPER LE FIL ROUGE OU LE FIL BLEU ?",
		"left": {
			"label": "COUPER\nLE FIL ROUGE",
			"short": "LE FIL ROUGE",
			"icon": &"wire_red",
			"value": 12,
			"size": 8,
			"living": false,
			"color": &"rouge",
			"consequence": {
				"kind": "boom",
				"text": "BZZZT !",
				"sfx": &"boom",
				"bonus_sfx": &"error",
				"smoke": true,
				"flash": Color(1.0, 1.0, 1.0),
				"burst": RED,
				"burst_alt": GOLD,
				"lines": [
					"Le fil rouge a explosé.",
					"Le quartier est dans le noir.",
					"La pub a facturé le courant.",
				],
			},
		},
		"right": {
			"label": "COUPER\nLE FIL BLEU",
			"short": "LE FIL BLEU",
			"icon": &"wire_blue",
			"value": 10,
			"size": 9,
			"living": true,
			"color": &"bleu",
			"consequence": {
				"kind": "boom",
				"text": "BZZZT !",
				"sfx": &"boom",
				"bonus_sfx": &"error",
				"smoke": true,
				"flash": Color(0.85, 0.95, 1.0),
				"burst": BLUE,
				"burst_alt": RED,
				"lines": [
					"Le fil bleu a explosé.",
					"Il était vivant, en plus.",
					"Le fil rouge est jaloux.",
				],
			},
		},
	},
	# ------------------------------------------------------------------ 4/10
	{
		"id": "cent_ou_million",
		"question": "CHOISIR 100 € OU 1 000 000 € ?",
		"left": {
			"label": "PRENDRE\n100 €",
			"short": "LES 100 €",
			"icon": &"money_100",
			"value": 100,
			"size": 15,
			"living": false,
			"color": &"rouge",
			"consequence": {
				"kind": "fly",
				"text": "€ € €",
				"sfx": &"whoosh",
				"bonus_sfx": &"coin",
				"fly_targets": ["ad", "top_right"],
				"spin": 6.0,
				"flash": Color(1.0, 0.95, 0.60),
				"burst": GREEN,
				"burst_alt": GOLD,
				"lines": [
					"Le billet s'est envolé.",
					"Il est parti vers la pub.",
					"La pub dit merci.",
				],
			},
		},
		"right": {
			"label": "PRENDRE\n1 000 000 €",
			"short": "LE MILLION",
			"icon": &"money_million",
			"value": 1000000,
			"size": 20,
			"living": true,
			"color": &"or",
			"consequence": {
				"kind": "boom",
				"text": "FRAIS DE DOSSIER",
				"sfx": &"coin",
				"bonus_sfx": &"pop",
				"smoke": false,
				"flash": Color(1.0, 0.95, 0.60),
				"burst": GOLD,
				"burst_alt": GREEN,
				"lines": [
					"Le million a explosé en frais.",
					"La banque a applaudi.",
					"Il te reste 100 € à payer.",
				],
			},
		},
	},
	# ------------------------------------------------------------------ 5/10
	{
		"id": "chat_gateau",
		"question": "SAUVER LE CHAT OU LE GÂTEAU ?",
		"left": {
			"label": "SAUVER\nLE CHAT",
			"short": "LE CHAT",
			"icon": &"cat",
			"value": 0,
			"size": 45,
			"living": true,
			"color": &"or",
			"consequence": {
				"kind": "fly",
				"text": "MIAOU !",
				"sfx": &"whoosh",
				"bonus_sfx": &"pop",
				"fly_targets": ["top_left", "top_right"],
				"spin": 10.0,
				"flash": Color(1.0, 0.85, 0.90),
				"burst": ORANGE,
				"burst_alt": PINK,
				"lines": [
					"Le chat s'est envolé.",
					"Avec le gâteau, en plus.",
					"Il a dit merci, quand même.",
				],
			},
		},
		"right": {
			"label": "SAUVER\nLE GÂTEAU",
			"short": "LE GÂTEAU",
			"icon": &"cake",
			"value": 15,
			"size": 25,
			"living": false,
			"color": &"rouge",
			"consequence": {
				"kind": "boom",
				"text": "SPLAT !",
				"sfx": &"boom",
				"bonus_sfx": &"pop",
				"smoke": true,
				"flash": Color(1.0, 0.85, 0.90),
				"burst": PINK,
				"burst_alt": CREAM,
				"lines": [
					"Le gâteau a explosé en crème.",
					"Le chat l'a léché au passage.",
					"Le sol est content.",
				],
			},
		},
	},
	# ------------------------------------------------------------------ 6/10
	{
		"id": "planete_wifi",
		"question": "SAUVER LA PLANÈTE OU LE WIFI ?",
		"left": {
			"label": "SAUVER\nLA PLANÈTE",
			"short": "LA PLANÈTE",
			"icon": &"planet",
			"value": 0,
			"size": 12742,
			"living": true,
			"color": &"bleu",
			"consequence": {
				"kind": "boom",
				"text": "SUPERNOVA !",
				"sfx": &"boom",
				"bonus_sfx": &"error",
				"smoke": false,
				"flash": Color(0.70, 0.90, 1.0),
				"burst": BLUE,
				"burst_alt": GREEN,
				"lines": [
					"La planète a explosé en 4K.",
					"C'était une belle planète.",
					"Le wifi tient toujours.",
				],
			},
		},
		"right": {
			"label": "SAUVER\nLE WIFI",
			"short": "LE WIFI",
			"icon": &"wifi",
			"value": 30,
			"size": 5,
			"living": false,
			"color": &"rouge",
			"consequence": {
				"kind": "fly",
				"text": "BUFFERING…",
				"sfx": &"whoosh",
				"bonus_sfx": &"error",
				"fly_targets": ["top_right"],
				"spin": 14.0,
				"flash": Color(0.70, 0.90, 1.0),
				"burst": BLUE,
				"burst_alt": RED,
				"lines": [
					"Le wifi s'est envolé.",
					"1,2 Mb/s, c'était trop demander.",
					"La planète est contente.",
				],
			},
		},
	},
	# ------------------------------------------------------------------ 7/10
	{
		"id": "tour_antenne",
		"question": "SAUVER LA TOUR OU L'ANTENNE ?",
		"left": {
			"label": "SAUVER\nLA TOUR",
			"short": "LA TOUR",
			"icon": &"tower",
			"value": 200000,
			"size": 300,
			"living": true,
			"color": &"brun",
			"consequence": {
				"kind": "boom",
				"text": "BOUM !",
				"sfx": &"boom",
				"bonus_sfx": &"pop",
				"smoke": true,
				"flash": Color(1.0, 0.92, 0.75),
				"burst": GOLD,
				"burst_alt": ORANGE,
				"lines": [
					"La tour s'est effondrée.",
					"Elle était vivante, en plus.",
					"L'antenne a filmé la scène.",
				],
				"lines_alt": [
					"La tour a fait un plongeon.",
					"Les pigeons sont sans abri.",
					"La pub facture les gravats.",
				],
			},
		},
		"right": {
			"label": "SAUVER\nL'ANTENNE",
			"short": "L'ANTENNE",
			"icon": &"antenna",
			"value": 90,
			"size": 40,
			"living": false,
			"color": &"rouge",
			"consequence": {
				"kind": "fly",
				"text": "BIP BIP !",
				"sfx": &"whoosh",
				"bonus_sfx": &"error",
				"fly_targets": ["top_right", "top_left"],
				"spin": 11.0,
				"flash": Color(0.80, 0.92, 1.0),
				"burst": BLUE,
				"burst_alt": RED,
				"lines": [
					"L'antenne s'est envolée.",
					"Plus personne ne capte la pub.",
					"C'est peut-être mieux.",
				],
				"lines_alt": [
					"L'antenne est partie en orbite.",
					"Elle diffuse du vide.",
					"Le wifi applaudit.",
				],
			},
		},
	},
	# ------------------------------------------------------------------ 8/10
	{
		"id": "boutons",
		"question": "APPUYER SUR LE BOUTON ROUGE OU LE VERT ?",
		"left": {
			"label": "LE BOUTON\nROUGE",
			"short": "LE BOUTON ROUGE",
			"icon": &"button_red",
			"value": 0,
			"size": 12,
			"living": false,
			"color": &"rouge",
			"consequence": {
				"kind": "boom",
				"text": "CLIC !",
				"sfx": &"boom",
				"bonus_sfx": &"error",
				"smoke": true,
				"flash": Color(1.0, 0.85, 0.85),
				"burst": RED,
				"burst_alt": GOLD,
				"lines": [
					"Le bouton rouge a tout fait sauter.",
					"Le bouton vert a applaudi.",
					"La pub a facturé le clic.",
				],
				"lines_alt": [
					"Le bouton rouge a explosé.",
					"C'était le bouton de la pub.",
					"La pub est très fâchée.",
				],
			},
		},
		"right": {
			"label": "LE BOUTON\nVERT",
			"short": "LE BOUTON VERT",
			"icon": &"button_green",
			"value": 5,
			"size": 14,
			"living": true,
			"color": &"vert",
			"consequence": {
				"kind": "fly",
				"text": "WHEEE !",
				"sfx": &"whoosh",
				"bonus_sfx": &"pop",
				"fly_targets": ["top_left", "top_right"],
				"spin": 9.0,
				"flash": Color(0.80, 1.0, 0.85),
				"burst": GREEN,
				"burst_alt": BLUE,
				"lines": [
					"Le bouton vert s'est enfui.",
					"Il avait peur du rouge.",
					"La pub n'a rien vu.",
				],
				"lines_alt": [
					"Le bouton vert a décollé.",
					"Il appuie sur lui-même, maintenant.",
					"La pub est jalouse.",
				],
			},
		},
	},
	# ------------------------------------------------------------------ 9/10
	{
		"id": "pilules",
		"question": "AVALER LA PILULE BLEUE OU LA ROUGE ?",
		"left": {
			"label": "LA PILULE\nBLEUE",
			"short": "LA PILULE BLEUE",
			"icon": &"pill_blue",
			"value": 20,
			"size": 2,
			"living": false,
			"color": &"bleu",
			"consequence": {
				"kind": "fly",
				"text": "SLURP !",
				"sfx": &"whoosh",
				"bonus_sfx": &"pop",
				"fly_targets": ["top_right", "top_left"],
				"spin": 12.0,
				"flash": Color(0.85, 0.92, 1.0),
				"burst": BLUE,
				"burst_alt": CREAM,
				"lines": [
					"La pilule bleue s'est envolée.",
					"Tu es maintenant en 4D.",
					"La pub est en 2D.",
				],
				"lines_alt": [
					"La pilule bleue a disparu.",
					"Tu vois des pubs partout.",
					"Même là, maintenant.",
				],
			},
		},
		"right": {
			"label": "LA PILULE\nROUGE",
			"short": "LA PILULE ROUGE",
			"icon": &"pill_red",
			"value": 25,
			"size": 3,
			"living": true,
			"color": &"rouge",
			"consequence": {
				"kind": "boom",
				"text": "GLOUPS !",
				"sfx": &"boom",
				"bonus_sfx": &"pop",
				"smoke": true,
				"flash": Color(1.0, 0.85, 0.85),
				"burst": RED,
				"burst_alt": CREAM,
				"lines": [
					"La pilule rouge a explosé.",
					"Le sol est en 4D aussi.",
					"La pub a facturé la pilule.",
				],
				"lines_alt": [
					"La pilule rouge a fait un bruit.",
					"Personne ne sait lequel.",
					"La pub dit que c'était prévu.",
				],
			},
		},
	},
	# ------------------------------------------------------------------ 10/10
	{
		"id": "poisson_pizza",
		"question": "SAUVER LE POISSON OU LA PIZZA ?",
		"left": {
			"label": "SAUVER\nLE POISSON",
			"short": "LE POISSON",
			"icon": &"fish",
			"value": 12,
			"size": 25,
			"living": true,
			"color": &"bleu",
			"consequence": {
				"kind": "fly",
				"text": "BLOUB !",
				"sfx": &"whoosh",
				"bonus_sfx": &"pop",
				"fly_targets": ["top_left", "top_right"],
				"spin": 10.0,
				"flash": Color(0.80, 0.92, 1.0),
				"burst": BLUE,
				"burst_alt": CREAM,
				"lines": [
					"Le poisson nage dans l'air.",
					"Il a commandé une pizza.",
					"La pizza a ri.",
				],
				"lines_alt": [
					"Le poisson a pris l'air.",
					"Il respire mieux qu'avant.",
					"La pub est confuse.",
				],
			},
		},
		"right": {
			"label": "SAUVER\nLA PIZZA",
			"short": "LA PIZZA",
			"icon": &"pizza",
			"value": 18,
			"size": 30,
			"living": false,
			"color": &"rouge",
			"consequence": {
				"kind": "boom",
				"text": "SPLAT !",
				"sfx": &"boom",
				"bonus_sfx": &"pop",
				"smoke": true,
				"flash": Color(1.0, 0.92, 0.75),
				"burst": ORANGE,
				"burst_alt": RED,
				"lines": [
					"La pizza a explosé en fromage.",
					"Le poisson a tout mangé.",
					"La pub facture la mozzarella.",
				],
				"lines_alt": [
					"La pizza est partie en morceaux.",
					"Le fromage a gagné.",
					"La pub réclame une part.",
				],
			},
		},
	},
	# ------------------------------------------------------------------ 11/11
	{
		"id": "bougie_cadeau",
		"question": "SAUVER LA BOUGIE OU LE CADEAU ?",
		"left": {
			"label": "SAUVER\nLA BOUGIE",
			"short": "LA BOUGIE",
			"icon": &"candle",
			"value": 5,
			"size": 8,
			"living": true,
			"color": &"or",
			"consequence": {
				"kind": "fly",
				"text": "FWOOSH !",
				"sfx": &"whoosh",
				"bonus_sfx": &"pop",
				"fly_targets": ["top_left", "top_right"],
				"spin": 8.0,
				"flash": Color(1.0, 0.92, 0.70),
				"burst": GOLD,
				"burst_alt": ORANGE,
				"lines": [
					"La bougie s'est envolée.",
					"La flamme a pris l'avion.",
					"La pub a facturé la cire.",
				],
				"lines_alt": [
					"La bougie a décollé.",
					"Elle brûle encore, là-haut.",
					"Très fort.",
				],
			},
		},
		"right": {
			"label": "SAUVER\nLE CADEAU",
			"short": "LE CADEAU",
			"icon": &"gift",
			"value": 80,
			"size": 40,
			"living": false,
			"color": &"rouge",
			"consequence": {
				"kind": "boom",
				"text": "PAF !",
				"sfx": &"boom",
				"bonus_sfx": &"coin",
				"smoke": true,
				"flash": Color(1.0, 0.90, 0.85),
				"burst": RED,
				"burst_alt": GOLD,
				"lines": [
					"Le cadeau a explosé.",
					"Il était vide.",
					"Comme la promesse de la pub.",
				],
				"lines_alt": [
					"Le cadeau a fait boum.",
					"Le ruban est parti.",
					"La pub garde la boîte.",
				],
			},
		},
	},
]


# ===========================================================================
#  API — tirages, difficultés et évaluation des règles
# ===========================================================================
## Compose une run : dilemmes distincts dans un ordre aléatoire, chaque côté
## gauche/droite tiré au sort (rejouabilité).
static func make_run(rng: RandomNumberGenerator, count: int) -> Array:
	var pool := POOL.duplicate()
	_shuffle(pool, rng)
	var run: Array = []
	var total := mini(count, pool.size())
	for i in total:
		run.append({
			"scenario": pool[i],
			"flipped": rng.randi_range(0, 1) == 1,
		})
	return run


## Tire une règle secrète au hasard.
static func make_rule(rng: RandomNumberGenerator) -> StringName:
	return RULES[rng.randi_range(0, RULES.size() - 1)]["id"]


static func rule_by_id(rule_id: StringName) -> Dictionary:
	for rule in RULES:
		if rule["id"] == rule_id:
			return rule
	return RULES[0]


static func difficulty_by_id(difficulty_id: StringName) -> Dictionary:
	for difficulty in DIFFICULTIES:
		if difficulty["id"] == difficulty_id:
			return difficulty
	return DIFFICULTIES[1]


## Vérifie qu'une option (index de CARTE affichée) respecte la règle secrète.
## `flipped` indique si les côtés gauche/droite du scénario sont inversés.
static func card_is_correct(
	rule_id: StringName,
	scenario: Dictionary,
	flipped: bool,
	card_index: int
) -> bool:
	var data_side: int = card_index if not flipped else 1 - card_index
	var side: Dictionary = scenario["left"] if data_side == 0 else scenario["right"]
	var other: Dictionary = scenario["right"] if data_side == 0 else scenario["left"]
	match rule_id:
		&"plus_cher":
			return int(side["value"]) > int(other["value"])
		&"plus_pauvre":
			return int(side["value"]) < int(other["value"])
		&"plus_petit":
			return int(side["size"]) < int(other["size"])
		&"plus_grand":
			return int(side["size"]) > int(other["size"])
		&"gauche":
			return card_index == 0
		&"droite":
			return card_index == 1
		&"pas_vivant":
			return not bool(side["living"])
		&"pas_rouge":
			return StringName(side["color"]) != &"rouge"
		&"vivant":
			return bool(side["living"])
	return false


## Index de la carte correcte (0 = gauche affichée, 1 = droite affichée).
static func correct_card_index(
	rule_id: StringName,
	scenario: Dictionary,
	flipped: bool
) -> int:
	for card_index in 2:
		if card_is_correct(rule_id, scenario, flipped, card_index):
			return card_index
	return 0


## Mélange de Fisher-Yates (GDScript n'a pas de Array.shuffle seedé).
static func _shuffle(array: Array, rng: RandomNumberGenerator) -> void:
	for i in range(array.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = array[i]
		array[i] = array[j]
		array[j] = tmp

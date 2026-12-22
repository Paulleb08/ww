#!/usr/bin/env bash
# Construit Hexagone_GTA.dmg : auto-test → export Godot (macOS Apple Silicon, signé ad hoc)
# → Hexagone.app → image disque avec un raccourci vers /Applications (glisser-déposer).
#
# Usage : scripts/build_dmg.sh [--skip-tests]
#   GODOT=/chemin/vers/Godot   exécutable Godot 4.3+ (sinon : godot4, godot, /Applications/Godot.app)
#   OUT=/dossier               où écrire le .dmg (défaut : racine du projet)
#
# Prérequis : modèles d'export Godot de la même version (Éditeur → Gérer les modèles d'export).
# Sur macOS le .dmg est créé avec hdiutil (UDZO compressé). Sous Linux, repli sur une image
# hybride ISO/HFS+ (xorriso) que macOS monte aussi. genisoimage est écarté : son HFS perd les droits Unix.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$ROOT/build"
OUT="${OUT:-$ROOT}"
DMG="$OUT/Hexagone_GTA.dmg"
APP="Hexagone.app"
SKIP_TESTS=0
for arg in "$@"; do
	case "$arg" in
		--skip-tests) SKIP_TESTS=1 ;;
		-h|--help) sed -n '2,12p' "$0"; exit 0 ;;
		*) echo "Option inconnue : $arg" >&2; exit 2 ;;
	esac
done

die() { echo "ERREUR : $*" >&2; exit 1; }
step() { printf '\n==> %s\n' "$*"; }

# --- Godot ---------------------------------------------------------------------------------------
if [[ -z "${GODOT:-}" ]]; then
	for c in godot4 godot /Applications/Godot.app/Contents/MacOS/Godot; do
		if command -v "$c" >/dev/null 2>&1; then GODOT="$(command -v "$c")"; break; fi
	done
fi
[[ -n "${GODOT:-}" && -x "$GODOT" ]] || die "Godot introuvable. Indiquez-le : GODOT=/Applications/Godot.app/Contents/MacOS/Godot $0"
VERSION="$("$GODOT" --version | tail -n 1)" # ex. 4.3.stable.official.77dcf97d8
[[ "$VERSION" =~ ^([0-9]+)\.([0-9]+) ]] || die "version de Godot illisible : $VERSION"
if (( BASH_REMATCH[1] < 4 || (BASH_REMATCH[1] == 4 && BASH_REMATCH[2] < 3) )); then
	die "Godot 4.3 ou plus requis (trouvé : $VERSION)"
fi
TEMPLATE_VERSION="$(sed -E 's/^([0-9]+(\.[0-9]+)+\.[a-z]+[0-9]*)\..*$/\1/' <<<"$VERSION")" # 4.3.stable
if [[ "$(uname)" == "Darwin" ]]; then
	TEMPLATES="$HOME/Library/Application Support/Godot/export_templates/$TEMPLATE_VERSION"
else
	TEMPLATES="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$TEMPLATE_VERSION"
fi
[[ -f "$TEMPLATES/macos.zip" ]] || die "modèle d'export macOS absent ($TEMPLATES/macos.zip).
  Dans l'éditeur Godot : Éditeur → Gérer les modèles d'export → Télécharger et installer."
echo "Godot $VERSION ($GODOT)"

cd "$ROOT"
"$GODOT" --headless --path "$ROOT" --editor --quit >/dev/null 2>&1 || true # cache des classes (class_name)

# --- Auto-test -----------------------------------------------------------------------------------
if (( SKIP_TESTS == 0 )); then
	step "Auto-test "
	LOG="$(mktemp)"
	if ! "$GODOT" --headless --path "$ROOT" res://tests/selftest.tscn >"$LOG" 2>&1; then
		grep -E 'FAIL|SCRIPT ERROR|selftest :' "$LOG" >&2 || tail -n 20 "$LOG" >&2
		die "auto-test en échec : pas de build (journal : $LOG)"
	fi
	grep -E 'selftest :' "$LOG"
	rm -f "$LOG"
fi

# --- Export --------------------------------------------------------------------------------------
step "Export macOS (Apple Silicon)"
rm -rf "$BUILD"
mkdir -p "$BUILD/app" "$BUILD/dmg" "$OUT"
"$GODOT" --headless --path "$ROOT" --export-release "macOS" "$BUILD/Hexagone.zip"
[[ -f "$BUILD/Hexagone.zip" ]] || die "l'export n'a produit aucun fichier"
if command -v ditto >/dev/null 2>&1; then
	ditto -x -k "$BUILD/Hexagone.zip" "$BUILD/app" # garde attributs et liens symboliques
else
	unzip -q "$BUILD/Hexagone.zip" -d "$BUILD/app"
fi
EXPORTED="$(find "$BUILD/app" -maxdepth 1 -name '*.app' -print -quit)"
[[ -n "$EXPORTED" ]] || die "aucune application .app dans l'export"
mv "$EXPORTED" "$BUILD/dmg/$APP"
chmod +x "$BUILD/dmg/$APP/Contents/MacOS/"*
if command -v codesign >/dev/null 2>&1; then
	xattr -cr "$BUILD/dmg/$APP" 2>/dev/null || true
	lipo "$BUILD/dmg/$APP/Contents/MacOS/Hexagone" -thin arm64 -output "$BUILD/arm64" && mv "$BUILD/arm64" "$BUILD/dmg/$APP/Contents/MacOS/Hexagone"
	chmod +x "$BUILD/dmg/$APP/Contents/MacOS/Hexagone"
	codesign --force --deep --sign - "$BUILD/dmg/$APP" # ad hoc : obligatoire sur Apple Silicon
	codesign --verify --deep --strict "$BUILD/dmg/$APP"
else
	python3 "$ROOT/scripts/sign_adhoc.py" "$BUILD/dmg/$APP" # la signature SHA-1 de Godot est refusée par macOS
fi

# --- Image disque --------------------------------------------------------------------------------
step "Image disque $DMG"
ln -s /Applications "$BUILD/dmg/Applications"
rm -f "$DMG"
if command -v hdiutil >/dev/null 2>&1; then
	hdiutil create -volname "Hexagone" -srcfolder "$BUILD/dmg" -fs HFS+ -format UDZO -ov "$DMG" >/dev/null
	hdiutil verify "$DMG" >/dev/null
elif command -v xorriso >/dev/null 2>&1; then
	# HFS+ : garde le bit exécutable et le lien Applications ; UTF-8 pour le « À » du nom du binaire.
	echo "hdiutil absent (pas sur macOS) : image hybride ISO/HFS+ non compressée."
	LC_ALL=C.UTF-8 xorriso -as mkisofs -quiet -input-charset utf-8 -V Hexagone -R -hfsplus -o "$DMG" "$BUILD/dmg" 2>&1 | grep -v "character set" || true
else
	die "ni hdiutil (macOS) ni xorriso (Linux : apt install xorriso) : impossible de créer l'image disque"
fi
[[ -s "$DMG" ]] || die "image disque vide"
echo
echo "OK : $DMG ($(du -h "$DMG" | cut -f1))"
echo "Ouvrir l'image, glisser Hexagone dans Applications. Premier lancement : clic droit → Ouvrir (macOS 15 : Réglages → Confidentialité et sécurité → Ouvrir quand même)"
echo "(application signée ad hoc, non notariée)."

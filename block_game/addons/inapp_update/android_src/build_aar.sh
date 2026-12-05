#!/usr/bin/env bash
# Cascado 0.24: сборка Android-плагина In-App Updates в addons/inapp_update/bin/CascadoInAppUpdate.aar
# Нужны: JDK 17+, Android SDK (ANDROID_HOME или ~/tools/android-sdk), Gradle 8.7+ (GRADLE или gradle в PATH).
# Классы Godot берутся из шаблонов экспорта Godot 4.7 (GODOT_ANDROID_SOURCE_ZIP — путь к android_source.zip).
# Готовый .aar лежит в репозитории: пересобирать нужно только после правки InAppUpdatePlugin.java.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC_ZIP="${GODOT_ANDROID_SOURCE_ZIP:-$HOME/.local/share/godot/export_templates/4.7.stable/android_source.zip}"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/tools/android-sdk}"
GRADLE="${GRADLE:-gradle}"
[ -f "$SRC_ZIP" ] || { echo "нет $SRC_ZIP (шаблоны экспорта Godot 4.7)"; exit 1; }
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$HERE/libs"
unzip -q -o -j "$SRC_ZIP" libs/release/godot-lib.template_release.aar -d "$TMP"
unzip -q -o "$TMP/godot-lib.template_release.aar" classes.jar -d "$TMP"
cp "$TMP/classes.jar" "$HERE/libs/godot-lib.jar"
echo "sdk.dir=$ANDROID_HOME" > "$HERE/local.properties"
(cd "$HERE" && "$GRADLE" --no-daemon -q assembleRelease)
mkdir -p "$HERE/../bin"
cp "$HERE/build/outputs/aar/"*-release.aar "$HERE/../bin/CascadoInAppUpdate.aar"
echo "готово: $(cd "$HERE/../bin" && pwd)/CascadoInAppUpdate.aar"

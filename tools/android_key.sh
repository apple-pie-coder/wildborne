# Sourced by tools/export.sh: the image, the settings and the keys for an Android build, as
# arguments for docker in `android_key`.
#
# Android installs an update only when it is signed with the same key as the game before it.
# That key is never part of the repository. It lies in .cache/android, or comes from
#   WB_ANDROID_KEYSTORE (a file) and WB_ANDROID_KEYSTORE_PASSWORD.
docker image inspect wildborne-android >/dev/null 2>&1 || docker build -q -t wildborne-android tools/docker/android
mkdir -p .cache/android .cache/home/.config/godot
keytool() { docker run --rm -v "$PWD/.cache/android:/keys" wildborne-android keytool "$@"; }
[ -s .cache/android/debug.keystore ] || keytool -genkeypair -keystore /keys/debug.keystore -storepass android -keypass android -alias androiddebugkey \
  -dname "CN=Android Debug,O=Android,C=US" -keyalg RSA -keysize 2048 -validity 10000 2>/dev/null
settings=.cache/home/.config/godot/editor_settings-4.8.tres
[ -s "$settings" ] || printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' >"$settings"
for pair in "java_sdk_path=/opt/jdk" "android_sdk_path=/opt/android-sdk"; do
  sed -i "/^export\/android\/${pair%%=*} = /d" "$settings"; echo "export/android/${pair%%=*} = \"${pair#*=}\"" >>"$settings"
done
android_key=(-v "$PWD/.cache/android:/keys:ro" -e GODOT_ANDROID_KEYSTORE_DEBUG_PATH=/keys/debug.keystore -e GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey -e GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android)
if [ -n "${WB_ANDROID_KEYSTORE:-}" ]; then
  android_key+=(-v "$(realpath "$WB_ANDROID_KEYSTORE"):/release.keystore:ro" -e GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/release.keystore
    -e GODOT_ANDROID_KEYSTORE_RELEASE_USER="${WB_ANDROID_KEYSTORE_USER:-wildborne}" -e "GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=${WB_ANDROID_KEYSTORE_PASSWORD:-}")
fi

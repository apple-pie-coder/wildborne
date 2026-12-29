#!/usr/bin/env bash
# Makes the key that every Android version of the game is signed with, once and for all, in
# ~/.config/wildborne (or $WB_ANDROID_KEY_FOLDER), outside the repository. Whoever loses it
# cannot publish an update that installs over the game people have. Keep a copy elsewhere.
set -euo pipefail
cd "$(dirname "$0")/.."
folder="${WB_ANDROID_KEY_FOLDER:-$HOME/.config/wildborne}"
[ ! -e "$folder/android.keystore" ] || { echo "There is a key in $folder already. It stays."; exit 1; }
docker image inspect wildborne-android >/dev/null 2>&1 || docker build -q -t wildborne-android tools/docker/android
umask 077; mkdir -p "$folder"
head -c 24 /dev/urandom | base64 | tr -d '/+=\n' >"$folder/android.password"
docker run --rm -v "$folder:/keys" wildborne-android sh -c 'keytool -genkeypair -keystore /keys/android.keystore -storetype PKCS12 -alias wildborne \
  -storepass:file /keys/android.password -keypass:file /keys/android.password -dname "CN=Wildborne" -keyalg RSA -keysize 4096 -validity 20000' 2>/dev/null
chmod 600 "$folder/android.keystore"
[ -s "$folder/android.keystore" ] && echo "The key is in $folder: android.keystore and android.password. Keep a copy of both."

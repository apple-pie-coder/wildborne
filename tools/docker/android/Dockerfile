# Adds what Godot needs to pack and sign an Android build. All of it comes from Debian, so
# that nobody has to accept the licence of Google's SDK: Godot only looks for adb and
# apksigner in the places where that SDK would have them.
FROM wildborne-dev
RUN apt-get update && apt-get install -y --no-install-recommends \
      openjdk-21-jdk-headless apksigner zipalign aapt adb && rm -rf /var/lib/apt/lists/*
RUN set -eux; sdk=/opt/android-sdk; mkdir -p $sdk/platform-tools $sdk/build-tools/36.1.0 $sdk/platforms/android-36 $sdk/cmdline-tools/latest/bin; \
  ln -s "$(command -v adb)" $sdk/platform-tools/adb; for t in apksigner zipalign aapt; do ln -s "$(command -v $t)" $sdk/build-tools/36.1.0/$t; done; \
  ln -s "$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")" /opt/jdk
ENV ANDROID_HOME=/opt/android-sdk JAVA_HOME=/opt/jdk

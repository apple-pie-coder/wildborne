# Blender without a screen, only for tools/assets/animals.sh. The game does not need it.
#   docker build -t wildborne-blender tools/docker/blender
FROM debian:trixie-slim
ARG BLENDER=4.5.9
ARG SHA256=dcdc3eca6c9825bb35a8033b689c053f3cb5a9b0cd2a61b2eac2a49436b4ad3d
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl xz-utils \
      libx11-6 libxi6 libxxf86vm1 libxfixes3 libxrender1 libgl1 libegl1 libxkbcommon0 libsm6 libice6 libgomp1 \
  && rm -rf /var/lib/apt/lists/*
RUN set -eux; f="blender-${BLENDER}-linux-x64.tar.xz"; cd /tmp; \
  curl -fsSLO "https://download.blender.org/release/Blender${BLENDER%.*}/$f"; echo "$SHA256  $f" | sha256sum -c -; \
  mkdir /opt/blender; tar -xJf "$f" -C /opt/blender --strip-components=1; rm "$f"; ln -s /opt/blender/blender /usr/local/bin/blender

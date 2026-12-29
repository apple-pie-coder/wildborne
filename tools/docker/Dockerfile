# WILDBORNE build and test image: Godot 4.8 plus a virtual screen and a
# software Vulkan driver, so scenes can be rendered on a server without a GPU.
FROM debian:trixie-slim
ARG GODOT_VERSION=4.8-stable
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl unzip xvfb xauth mesa-vulkan-drivers libvulkan1 \
      libgl1 libgl1-mesa-dri libegl1 libx11-6 libxcursor1 libxinerama1 \
      libxrandr2 libxi6 libxkbcommon0 libxkbcommon-x11-0 libfontconfig1 libdbus-1-3 \
      python3 python3-numpy python3-pil \
  && rm -rf /var/lib/apt/lists/*
RUN set -eux; base="https://github.com/godotengine/godot-builds/releases/download/${GODOT_VERSION}"; \
  f="Godot_v${GODOT_VERSION}_linux.x86_64.zip"; cd /tmp; \
  curl -fsSLO "$base/$f"; curl -fsSL "$base/SHA512-SUMS.txt" | grep " $f\$" | sha512sum -c -; \
  unzip -q "$f"; install -m755 "Godot_v${GODOT_VERSION}_linux.x86_64" /usr/local/bin/godot; rm -rf /tmp/*
# For the tests of the updater.
RUN apt-get update && apt-get install -y --no-install-recommends git && rm -rf /var/lib/apt/lists/*
# Packs the music. The game itself needs nothing of this.
RUN apt-get update && apt-get install -y --no-install-recommends vorbis-tools && rm -rf /var/lib/apt/lists/*
ENV HOME=/home/wb XDG_RUNTIME_DIR=/tmp
RUN mkdir -p /home/wb && chmod 777 /home/wb
WORKDIR /game

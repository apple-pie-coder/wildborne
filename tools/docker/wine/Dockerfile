# Runs the Windows build on this computer. No proof that it works on Windows, but whatever
# fails here fails there as well. See tools/windows_check.sh.
FROM debian:trixie-slim
RUN apt-get update && apt-get install -y --no-install-recommends wine wine64 mesa-vulkan-drivers libvulkan1 xvfb xauth ca-certificates procps python3 && rm -rf /var/lib/apt/lists/*
ENV WINEDEBUG=-all WINEDLLOVERRIDES="mscoree,mshtml="

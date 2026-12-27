#!/bin/bash
# What the two private-repository jobs need: a full Docker, a cold multi-stage build, a hardened run, a kernel module.
t0=$(date +%s); lap() { local n; n=$(date +%s); echo "RESULT $1: $(( n - t0 )) s"; t0=$n; }
P=${P:-}; [ -z "$P" ] || export http_proxy=$P https_proxy=$P HTTP_PROXY=$P HTTPS_PROXY=$P no_proxy=localhost,127.0.0.1
mkdir -p /w && cd /w
cat > Dockerfile <<'D'
FROM mirror.gcr.io/library/rust:1-slim-trixie AS tool
RUN cargo install ripgrep --version 14.1.1 --locked --root /out
FROM mirror.gcr.io/library/python:3.13-slim-trixie
RUN apt-get update && apt-get install -y --no-install-recommends chromium fonts-liberation tesseract-ocr tini
COPY --from=tool /out/bin/rg /usr/local/bin/rg
RUN useradd -m u
USER u
D
A=(); [ -z "$P" ] || A=(--build-arg "http_proxy=$P" --build-arg "https_proxy=$P" --network host)
if docker build -q "${A[@]}" -t img . >/tmp/b 2>&1; then lap "cold image build"; else tail -15 /tmp/b; lap "image build FAILED"; fi
docker run --rm --network none --read-only --cap-drop ALL --security-opt no-new-privileges:true --tmpfs /tmp:size=1g --shm-size 512m img sh -c 'rg --version | head -1; HOME=/tmp chromium --headless --no-sandbox --disable-gpu --dump-dom "data:text/html,<p>page read</p>" 2>/dev/null' ; lap "hardened container with a browser"
modprobe wireguard && echo "RESULT wireguard module: loaded" || echo "RESULT wireguard module: MISSING"
printf 'services:\n  a: {image: img, command: [sleep, "60"], networks: [i], read_only: true, cap_drop: [ALL]}\nnetworks: {i: {internal: true}}\n' > compose.yaml
docker compose up -d --quiet-pull >/dev/null 2>&1 && echo "RESULT compose: $(docker compose ps -q | wc -l) service up" || echo "RESULT compose FAILED"
docker compose down >/dev/null 2>&1; lap "compose"

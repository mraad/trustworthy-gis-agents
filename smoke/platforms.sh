#!/usr/bin/env bash
# Docker manifest-selection check for the platforms slide ("an image built for each platform").
# 1. A single-architecture image (built for linux/arm64, as an Apple-silicon builder does by
#    default) is one manifest. A pull for linux/amd64 still yields arm64 (Docker only warns),
#    which an amd64 host cannot start. Emulation would hide that, so the test checks metadata.
# 2. A multi-architecture image is an index of linux/amd64 + linux/arm64; a pull for each
#    platform gets its own architecture, and the container runs.
# It does not test any named platform's runtime contract (ports, health checks, start-up):
# each platform the deck promises needs its own deployment test.
# Uses a throwaway local registry. Needs Docker with buildx and QEMU/Rosetta emulation.
set -euo pipefail
cd "$(dirname "$0")"
RUN=smoke-$$-$RANDOM            # per-run names: two runs, or older resources, never collide
fail() { echo "FAIL: $*"; exit 1; }

# Clean up only what this run created, recorded as each resource comes into existence.
REGISTRY_ID="" BUILDER="" TAGS=()
cleanup() {
  [ -n "$REGISTRY_ID" ] && docker rm -f "$REGISTRY_ID" >/dev/null 2>&1
  [ -n "$BUILDER" ] && docker buildx rm "$BUILDER" >/dev/null 2>&1
  [ ${#TAGS[@]} -gt 0 ] && docker image rm -f "${TAGS[@]}" >/dev/null 2>&1
  true
}
trap cleanup EXIT

REGISTRY_ID=$(docker run -d --rm -p 127.0.0.1::5000 --name "$RUN-registry" registry:2 2>/dev/null) ||
  fail "cannot start the local registry"
PORT=$(docker port "$REGISTRY_ID" 5000/tcp | head -1 | sed 's/.*://')
REG=127.0.0.1:$PORT
for _ in $(seq 20); do curl -sf "http://$REG/v2/" >/dev/null && break; sleep 0.5; done
SINGLE=$REG/agent:single MULTI=$REG/agent:multi
TAGS=("$SINGLE" "$MULTI")

platforms() {  # os/arch entries of the registry manifest (empty for a single manifest)
  curl -s -H 'Accept: application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json, application/vnd.docker.distribution.manifest.v2+json, application/vnd.oci.image.manifest.v1+json' \
    "http://$REG/v2/agent/manifests/$1" |
    python3 -c 'import json,sys; d=json.load(sys.stdin); print(" ".join(sorted({m["platform"]["os"]+"/"+m["platform"]["architecture"] for m in d.get("manifests",[]) if m["platform"]["os"]!="unknown"})))'
}

echo "== 1. single-architecture image (linux/arm64)"
docker build -q --platform linux/arm64 -t "$SINGLE" image >/dev/null
docker push -q "$SINGLE" >/dev/null
docker image rm -f "$SINGLE" >/dev/null
[ -z "$(platforms single)" ] || fail "expected a single manifest, got an index: $(platforms single)"
docker pull -q --platform linux/amd64 "$SINGLE" >/dev/null 2>&1
arch=$(docker image inspect -f '{{.Architecture}}' "$SINGLE")
[ "$arch" = arm64 ] || fail "single image is $arch"
echo "   registry holds one manifest; a pull for linux/amd64 yields $arch: an amd64 host cannot run it"

echo "== 2. multi-architecture image"
# the default docker driver cannot build multi-platform images
docker buildx create --name "$RUN-builder" --driver docker-container --driver-opt network=host >/dev/null
BUILDER=$RUN-builder
docker buildx build -q --builder "$BUILDER" --platform linux/amd64,linux/arm64 -t "$MULTI" --push image >/dev/null
[ "$(platforms multi)" = "linux/amd64 linux/arm64" ] || fail "index lists '$(platforms multi)'"
echo "   registry index lists: $(platforms multi)"
for p in linux/amd64 linux/arm64; do
  docker image rm -f "$MULTI" >/dev/null 2>&1 || true
  docker pull -q --platform "$p" "$MULTI" >/dev/null
  [ "$(docker image inspect -f '{{.Os}}/{{.Architecture}}' "$MULTI")" = "$p" ] || fail "pull for $p got another architecture"
  out=$(docker run --rm --platform "$p" "$MULTI")
  want=$([ "$p" = linux/amd64 ] && echo x86_64 || echo aarch64)
  [ "$out" = "agent ok on $want" ] || fail "$p printed '$out', want 'agent ok on $want'"
  echo "   $p: $out"
done
echo "PASS"

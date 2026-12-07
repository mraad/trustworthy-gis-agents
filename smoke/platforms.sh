#!/usr/bin/env bash
# Smoke test for the platforms slide: "same agent code, an image built for each platform".
# 1. An image built on an arm64 Mac without --platform holds one arm64 manifest. A pull for
#    linux/amd64 still yields arm64 (Docker only warns); on an amd64 host it cannot start
#    ("exec format error"). This Mac emulates amd64, so the test checks the architecture.
# 2. A multi-architecture image is an index of linux/amd64 + linux/arm64; each pull runs natively.
# Uses a throwaway local registry, so pulls behave as they do on a remote platform.
# Needs Docker with buildx and QEMU/Rosetta emulation (Docker Desktop or OrbStack).
set -euo pipefail
cd "$(dirname "$0")"
REG=localhost:5055
NAME=smoke-agent-registry
BUILDER=smoke-agent-multi  # the default docker driver cannot build multi-platform images
fail() { echo "FAIL: $*"; exit 1; }
platforms() {  # os/arch entries of the registry manifest (empty for a single manifest)
  curl -s -H 'Accept: application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json, application/vnd.docker.distribution.manifest.v2+json, application/vnd.oci.image.manifest.v1+json' \
    "http://$REG/v2/agent/manifests/$1" |
    python3 -c 'import json,sys; d=json.load(sys.stdin); print(" ".join(sorted({m["platform"]["os"]+"/"+m["platform"]["architecture"] for m in d.get("manifests",[]) if m["platform"]["os"]!="unknown"})))'
}
cleanup() {
  docker rm -f "$NAME" >/dev/null 2>&1 || true
  docker buildx rm "$BUILDER" >/dev/null 2>&1 || true
  docker image rm -f "$REG/agent:single" "$REG/agent:multi" >/dev/null 2>&1 || true
}
trap cleanup EXIT

docker run -d --rm -p 5055:5000 --name "$NAME" registry:2 >/dev/null 2>&1
for _ in $(seq 20); do curl -sf "http://$REG/v2/" >/dev/null && break; sleep 0.5; done

echo "== 1. single-architecture image (host default: $(docker version -f '{{.Server.Arch}}'))"
docker build -q -t "$REG/agent:single" image >/dev/null
docker push -q "$REG/agent:single" >/dev/null
docker image rm -f "$REG/agent:single" >/dev/null
[ -z "$(platforms single)" ] || fail "expected a single manifest, got an index: $(platforms single)"
docker pull -q --platform linux/amd64 "$REG/agent:single" >/dev/null 2>&1
arch=$(docker image inspect -f '{{.Architecture}}' "$REG/agent:single")
[ "$arch" = arm64 ] || fail "single image is $arch"
echo "   registry holds one manifest; a pull for linux/amd64 yields $arch: an amd64 host cannot run it"

echo "== 2. multi-architecture image"
docker buildx create --name "$BUILDER" --driver docker-container --driver-opt network=host >/dev/null
docker buildx build -q --builder "$BUILDER" --platform linux/amd64,linux/arm64 -t "$REG/agent:multi" --push image >/dev/null
[ "$(platforms multi)" = "linux/amd64 linux/arm64" ] || fail "index lists '$(platforms multi)'"
echo "   registry index lists: $(platforms multi)"
for p in linux/amd64 linux/arm64; do
  docker image rm -f "$REG/agent:multi" >/dev/null 2>&1 || true
  docker pull -q --platform "$p" "$REG/agent:multi" >/dev/null
  [ "$(docker image inspect -f '{{.Os}}/{{.Architecture}}' "$REG/agent:multi")" = "$p" ] || fail "pull for $p got another architecture"
  out=$(docker run --rm --platform "$p" "$REG/agent:multi")
  want=$([ "$p" = linux/amd64 ] && echo x86_64 || echo aarch64)
  [ "$out" = "agent ok on $want" ] || fail "$p printed '$out', want 'agent ok on $want'"
  echo "   $p: $out"
done
echo "PASS"

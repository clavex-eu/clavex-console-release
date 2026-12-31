#!/usr/bin/env bash
set -euo pipefail
umask 077
readonly repo=ghcr.io/clavex-eu/clavex-frontend
readonly version=3.3.0
readonly digest=sha256:f956328a07aa4fb77251c9baf4d5f8147767bcb790a67ee5cbd9b6d784a8167f
readonly image="$repo@$digest"
readonly identity=https://github.com/clavex-eu/clavex-console-release/.github/workflows/publish.yml@refs/heads/main
readonly mode=${1:?missing mode}
case "$mode" in inspect|verify|release) ;; *) exit 2 ;; esac
[[ "$GITHUB_REPOSITORY" == clavex-eu/clavex-console-release && "$GITHUB_REF" == refs/heads/main ]]
[[ "$GITHUB_EVENT_NAME" == workflow_dispatch && "$GITHUB_RUN_ATTEMPT" == 1 ]]
[[ "$GITHUB_ACTOR" == fcraviolatti && "$GITHUB_SHA" == "$(git rev-parse HEAD)" ]]
readonly temp_root=${RUNNER_TEMP:?}
work=$(mktemp -d "$temp_root/console.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cd "$work"
export DOCKER_CONFIG="$work/public"
mkdir "$DOCKER_CONFIG" private
# Keep the token out of tool setup and public reads.
token=${GH_TOKEN-}
unset GH_TOKEN
curl --proto '=https' --proto-redir '=https' -fsSL https://github.com/google/go-containerregistry/releases/download/v0.22.1/go-containerregistry_Linux_x86_64.tar.gz -o crane.tgz
echo '0ab7a1d6932a213aed964ce97666c3077fe691c8606413674a8b3e0b9ec4cda0  crane.tgz' | sha256sum --strict -c -
tar xzf crane.tgz crane
if [[ "$mode" != inspect ]]; then
  curl --proto '=https' --proto-redir '=https' -fsSL https://github.com/sigstore/cosign/releases/download/v3.1.6/cosign-linux-amd64 -o cosign
  echo '318a99ade4156a0c4113aa983b46c0a0830fa7896a096c63121ee47b610a94c6  cosign' | sha256sum --strict -c -
  chmod 700 cosign
fi
available() {
  ./crane ls "$repo" > tags
  test -s tags
  awk -v tag="$version" '$0 == tag {found=1} END {exit found ? 1 : 0}' tags
}
current_main() {
  test "$(GH_TOKEN="$token" gh api "repos/$GITHUB_REPOSITORY/commits/main" --jq .sha)" = "$GITHUB_SHA"
}
verify_signature() {
  ./cosign verify --certificate-identity "$identity" \
    --certificate-oidc-issuer https://token.actions.githubusercontent.com \
    --certificate-github-workflow-sha "$GITHUB_SHA" "$image" > verified.json
  test -s verified.json
}
target=$image
if [[ "$mode" == verify ]]; then
  target="$repo:$version"
else
  available
fi
test "$(./crane digest "$target")" = "$digest"
./crane pull "$target" layout --format=oci
python3 - "$digest" "$version" <<'PY'
import gzip, hashlib, json, pathlib, sys
root = pathlib.Path('layout')
def blob(desc):
    algorithm, value = desc['digest'].split(':')
    if algorithm != 'sha256' or len(value) != 64 or not all(c in '0123456789abcdef' for c in value):
        raise ValueError('unsupported digest')
    data = (root / 'blobs' / algorithm / value).read_bytes()
    if len(data) != desc['size'] or hashlib.sha256(data).hexdigest() != value:
        raise ValueError('descriptor mismatch')
    return data
desc, = json.loads((root / 'index.json').read_bytes())['manifests']
if desc['digest'] != sys.argv[1]:
    raise ValueError('unexpected image')
manifest = json.loads(blob(desc))
config = json.loads(blob(manifest['config']))
if (config['os'], config['architecture']) != ('linux', 'amd64'):
    raise ValueError('platform mismatch')
if config['config']['Labels']['org.opencontainers.image.version'] != sys.argv[2]:
    raise ValueError('version mismatch')
for layer, expected in zip(manifest['layers'], config['rootfs']['diff_ids'], strict=True):
    if 'sha256:' + hashlib.sha256(gzip.decompress(blob(layer))).hexdigest() != expected:
        raise ValueError('root filesystem mismatch')
print('Verified linux/amd64', desc['digest'])
PY
if [[ "$mode" == release ]]; then
  current_main
  printf '%s' "$token" | DOCKER_CONFIG="$work/private" ./crane auth login ghcr.io -u "$GITHUB_ACTOR" --password-stdin
  available
  DOCKER_CONFIG="$work/private" ./cosign sign --yes "$image"
  verify_signature
  current_main
  available
  DOCKER_CONFIG="$work/private" ./crane tag "$image" "$version"
  test "$(./crane digest "$repo:$version")" = "$digest"
elif [[ "$mode" == verify ]]; then
  verify_signature
fi

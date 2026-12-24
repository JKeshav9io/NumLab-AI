#!/usr/bin/env bash
set -euo pipefail

fail() {
  printf '%s\n' "$*" >&2
  exit 1
}

if (( $# != 5 )); then
  fail "Usage: $0 {package|verify} {backend|frontend} {fixture|release} SHA DIRECTORY"
fi

mode=$1 target=$2 profile=$3 sha=$4 output=$5
[[ $sha =~ ^[0-9a-f]{40}$ && ( $profile == fixture || $profile == release ) ]] ||
  fail "Expected a full source SHA and a fixture or release profile"
case "$target" in
  backend) files=(backend-source.tar.gz) ;;
  frontend) files=(web.tar.gz app-release.aab) ;;
  *) fail "Unknown artifact target: $target" ;;
esac
[[ -n $output ]] || fail "Artifact directory is required"
[[ $output == /* ]] || output="$PWD/$output"

checksums() {
  sha256sum --binary -- BUILD_INFO "${files[@]}"
}

verify_inventory() (
  cd -- "$1"
  shopt -s nullglob dotglob
  actual=(*)
  for file in BUILD_INFO SHA256SUMS "${files[@]}"; do
    [[ -f $file && ! -L $file && -s $file ]] || fail "Missing or invalid artifact: $file"
  done
  (( ${#actual[@]} == ${#files[@]} + 2 )) || fail "Unexpected artifact directory entries"
  grep -Fxq "source_sha=$sha" BUILD_INFO || fail "Artifact source SHA does not match"
  grep -Fxq "profile=$profile" BUILD_INFO || fail "Artifact profile does not match"
  grep -Fxq "target=$target" BUILD_INFO || fail "Artifact target does not match"
  checksums | diff - SHA256SUMS
)

required_output() {
  local label=$1 value
  shift
  value=$("$@") || fail "Failed to read $label"
  value=${value//$'\r'/}
  [[ $value =~ [^[:space:]] ]] || fail "Empty value for $label"
  printf '%s\n' "$value"
}

java_locale=(-J-Duser.language=en -J-Duser.country=US)
fixture_name='CN=NumLab CI only'

certificate_sha() {
  printf '%s\n' "$1" | awk '/^[[:space:]]*SHA256:/ && !seen {gsub(/:/, "", $2); print $2; seen=1}'
}

expected_release_certificate() {
  [[ -n ${NUMLAB_ANDROID_RELEASE_CERTIFICATE:-} && -f $NUMLAB_ANDROID_RELEASE_CERTIFICATE ]] ||
    fail "Set NUMLAB_ANDROID_RELEASE_CERTIFICATE to the approved public upload certificate"
  expected_cert=$(realpath -- "$NUMLAB_ANDROID_RELEASE_CERTIFICATE")
  local info
  info=$(required_output "approved Android certificate" keytool "${java_locale[@]}" -printcert -file "$expected_cert")
  if grep -Eiq '^Owner:.*CN=NumLab (CI only|Phase 2 fixture only)(,|[[:space:]]*$)' <<< "$info"; then
    fail "A disposable Android certificate cannot be approved for release packaging"
  fi
}

verify_bundle() {
  local bundle=$1 expected_cert_info expected_sha signed_info signed_sha signature
  expected_cert_info=$(required_output "expected Android certificate" keytool "${java_locale[@]}" -printcert -file "$expected_cert")
  expected_sha=$(certificate_sha "$expected_cert_info")
  signed_info=$(required_output "Android bundle signer" keytool "${java_locale[@]}" -printcert -jarfile "$bundle")
  signed_sha=$(certificate_sha "$signed_info")
  [[ $signed_sha =~ ^[A-Fa-f0-9]{64}$ && $signed_sha == "$expected_sha" ]] ||
    fail "Android bundle signer does not match the expected certificate"
  [[ $(grep -c '^Signer #[0-9][0-9]*:' <<< "$signed_info") == 1 ]] ||
    fail "Expected exactly one Android bundle signer"
  keytool -importcert -noprompt -storetype PKCS12 -keystore "$scratch/trusted.p12" \
    -storepass changeit -alias expected -file "$expected_cert" >/dev/null
  signature=$(required_output "Android bundle signature" jarsigner "${java_locale[@]}" -verify -strict \
    -keystore "$scratch/trusted.p12" -storepass changeit "$bundle" expected)
  grep -Fxq 'jar verified.' <<< "$signature" || fail "Android bundle signature verification failed"
  printf '%s\n' "$signed_sha"
}

make_scratch() {
  local parent
  parent=$(cd -- "${TMPDIR:-/tmp}" && pwd -P)
  scratch=$(mktemp -d "$parent/numlab-artifacts.XXXXXXXX")
  [[ $scratch == "$parent"/numlab-artifacts.* && ${scratch%/*} == "$parent" ]] ||
    fail "Unexpected temporary directory"
  trap 'cd -- "${scratch%/*}" && rm -rf -- "$scratch"' EXIT
}

case "$mode" in
  verify)
    verify_inventory "$output"
    if [[ $target == frontend && $profile == release ]]; then
      make_scratch
      expected_release_certificate
      signer_sha=$(verify_bundle "$output/app-release.aab")
      grep -Fxq "android_signer_sha256=$signer_sha" "$output/BUILD_INFO" ||
        fail "Android signer does not match the manifest"
    fi
    exit
    ;;
  package) ;;
  *) fail "Unknown artifact operation: $mode" ;;
esac

[[ $(git rev-parse HEAD) == "$sha" ]] || fail "Checkout HEAD does not match the requested source SHA"
[[ ! -e $output && ! -L $output ]] || fail "Artifact output directory must be new"
make_scratch
package_dir="$scratch/package"
mkdir -- "$package_dir"
os=$(required_output "operating system" uname -s)
arch=$(required_output "architecture" uname -m)
{
  printf 'source_sha=%s\nprofile=%s\ntarget=%s\nos=%s\narch=%s\n' "$sha" "$profile" "$target" "$os" "$arch"
  if [[ -n ${GITHUB_RUN_ID:-}${GITHUB_RUN_ATTEMPT:-} ]]; then
    [[ ${GITHUB_RUN_ID:-} =~ ^[0-9]+$ && ${GITHUB_RUN_ATTEMPT:-} =~ ^[0-9]+$ ]] ||
      fail "Both GitHub run ID and attempt are required in CI metadata"
    printf 'github_run=%s\ngithub_attempt=%s\n' "$GITHUB_RUN_ID" "$GITHUB_RUN_ATTEMPT"
  fi
} > "$package_dir/BUILD_INFO"

case "$target" in
  backend)
    node_version=$(required_output "Node version" node --version)
    npm_version=$(required_output "npm version" npm --version)
    printf 'node=%s\nnpm=%s\n' "$node_version" "$npm_version" >> "$package_dir/BUILD_INFO"
    git archive --format=tar "$sha" numlab-backend | gzip -n > "$package_dir/backend-source.tar.gz"
    ;;
  frontend)
    if [[ $profile == fixture ]]; then
      api_url=https://api.example.com/api/v1
      export NUMLAB_ANDROID_STORE_FILE="$scratch/fixture.p12"
      if command -v cygpath >/dev/null; then
        NUMLAB_ANDROID_STORE_FILE=$(cygpath -am "$NUMLAB_ANDROID_STORE_FILE")
      fi
      NUMLAB_ANDROID_STORE_PASSWORD=$(required_output "disposable signing password" openssl rand -hex 24)
      export NUMLAB_ANDROID_STORE_PASSWORD
      export NUMLAB_ANDROID_KEY_PASSWORD="$NUMLAB_ANDROID_STORE_PASSWORD" NUMLAB_ANDROID_KEY_ALIAS=numlab-ci
      expected_cert="$scratch/fixture.pem"
      keytool -genkeypair -storetype PKCS12 -keystore "$NUMLAB_ANDROID_STORE_FILE" \
        -storepass:env NUMLAB_ANDROID_STORE_PASSWORD -keypass:env NUMLAB_ANDROID_KEY_PASSWORD \
        -alias "$NUMLAB_ANDROID_KEY_ALIAS" -keyalg RSA -keysize 2048 -validity 2 -dname "$fixture_name"
      keytool -exportcert -rfc -keystore "$NUMLAB_ANDROID_STORE_FILE" \
        -storepass:env NUMLAB_ANDROID_STORE_PASSWORD -alias "$NUMLAB_ANDROID_KEY_ALIAS" -file "$expected_cert"
    else
      expected_release_certificate
      api_url=${API_BASE_URL:?Set API_BASE_URL to the approved versioned HTTPS URL}
      [[ -n ${NUMLAB_ANDROID_STORE_FILE:-} && -f $NUMLAB_ANDROID_STORE_FILE ]] ||
        fail "Set NUMLAB_ANDROID_STORE_FILE to the approved upload keystore"
      NUMLAB_ANDROID_STORE_FILE=$(realpath -- "$NUMLAB_ANDROID_STORE_FILE")
      if command -v cygpath >/dev/null; then
        NUMLAB_ANDROID_STORE_FILE=$(cygpath -am "$NUMLAB_ANDROID_STORE_FILE")
      fi
    fi
    flutter_info=$(required_output "Flutter version" flutter --version --machine)
    java_info=$(required_output "Java version" java --version)
    source_time=$(required_output "source commit timestamp" git show -s --format=%ct "$sha")
    git archive --format=tar "$sha" numlab-frontend | tar -xf - -C "$scratch"
    cd -- "$scratch/numlab-frontend"
    [[ ! -e build && ! -L build && ! -e .dart_tool && ! -L .dart_tool ]] ||
      fail "Source archive unexpectedly contains Flutter build state"
    gradle_wrapper=$(required_output "Gradle wrapper checksum" sha256sum android/gradle/wrapper/gradle-wrapper.properties)
    flutter pub get --enforce-lockfile
    flutter build web --release --no-pub --no-wasm-dry-run "--dart-define=API_BASE_URL=$api_url"
    flutter build appbundle --release --no-pub "--dart-define=API_BASE_URL=$api_url"
    aab=build/app/outputs/bundle/release/app-release.aab
    for payload in build/web/index.html build/web/main.dart.js "$aab"; do
      [[ -f $payload && ! -L $payload && -s $payload ]] || fail "Missing Flutter build output: $payload"
    done
    signer_sha=$(verify_bundle "$aab")
    printf '%s\n%s\ngradle_wrapper=%s\nandroid_signer_sha256=%s\n' \
      "$flutter_info" "$java_info" "$gradle_wrapper" "$signer_sha" >> "$package_dir/BUILD_INFO"
    tar --sort=name --mtime="@$source_time" --owner=0 --group=0 --numeric-owner \
      -cf - -C build/web . | gzip -n > "$package_dir/web.tar.gz"
    cp -- "$aab" "$package_dir/app-release.aab"
    ;;
esac

(cd -- "$package_dir"; checksums > SHA256SUMS)
verify_inventory "$package_dir"
mkdir -- "$output"
mv -- "$package_dir/"* "$output/"

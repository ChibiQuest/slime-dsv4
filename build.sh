#!/usr/bin/env bash
set -euo pipefail

usage() {
    echo 'Usage: bash build.sh cann FOUNDATION_CONTEXT MAIN_BUNDLE BRIDGE_BUNDLE' >&2
    echo '       bash build.sh offline MAIN_BUNDLE BRIDGE_BUNDLE' >&2
    echo '       bash build.sh pack MAIN_BUNDLE BRIDGE_BUNDLE OUTPUT.tar' >&2
    echo '       bash build.sh pack-cann FOUNDATION_CONTEXT MAIN_BUNDLE BRIDGE_BUNDLE OUTPUT.tar' >&2
    echo '       bash build.sh BRIDGE_BUNDLE' >&2
    exit 2
}

recipe=$(cd "$(dirname "$0")" && pwd)
mode=${1:-}
case "$mode" in
    cann) [[ $# == 4 ]] || usage; foundation=$(realpath "$2"); main=$(realpath "$3"); bridge=$(realpath "$4") ;;
    offline) [[ $# == 3 ]] || usage; main=$(realpath "$2"); bridge=$(realpath "$3") ;;
    pack) [[ $# == 4 ]] || usage; main=$(realpath "$2"); bridge=$(realpath "$3"); output=$(realpath -m "$4") ;;
    pack-cann) [[ $# == 5 ]] || usage; foundation=$(realpath "$2"); main=$(realpath "$3"); bridge=$(realpath "$4"); output=$(realpath -m "$5") ;;
    *) [[ $# == 1 && -d "$1" ]] || usage; mode=upgrade; bridge=$(realpath "$1") ;;
esac

cann=quay.io/ascend/cann:9.1.0-950-ubuntu22.04-py3.12
pr154=slime-ascend:9.1.0-a5-py3.12-pr154-4da343c-step1
grpo=slime-pr154:sglang-main-303484f3-a5-grpo4x4
context=$(mktemp -d)
trap 'rm -rf -- "$context"' EXIT

check_image() {
    if [[ "$(docker image inspect -f '{{.Id}} {{.Architecture}}' "$1")" != "sha256:$2 arm64" ]]; then
        echo "Expected arm64 image $1 with config ID sha256:$2" >&2
        exit 1
    fi
}

# Stage only the recorded files, even when the operator supplies a larger directory.
stage_files() {
    local names=$1 src=$2 dest=$3 expected=$4 name actual
    while IFS= read -r name; do
        mkdir -p "$(dirname "$dest/$name")"
        cp -L --preserve=mode,timestamps "$src/$name" "$dest/$name"
    done < "$names"
    actual=$(cd "$dest" && while IFS= read -r name; do sha256sum -- "$name" || exit 1; done < "$names" | sha256sum)
    if [[ ${actual%% *} != "$expected" ]]; then
        echo "Inputs differ from the recorded bundle: $names" >&2
        exit 1
    fi
}

# Reuse the suffix of the same Dockerfile when starting with a verified intermediate image.
start_at() {
    local marker=$1 from=$2
    awk -v marker="$marker" -v from="$from" '
        $0 == marker { print from; found=1; next }
        found { print }
        END { if (!found) exit 1 }
    ' "$recipe/Dockerfile" > "$context/Dockerfile"
}

options=(--network none)
if [[ $mode == cann || $mode == pack-cann ]]; then
    if [[ $mode == cann ]]; then
        if ! docker image inspect "$cann" >/dev/null 2>&1; then docker pull "$cann"; fi
        check_image "$cann" 33b55f161cda6019a758c9d7a9aaeea009ec1b1849a94b92ffa53b876fad508f
    fi
    stage_files "$recipe/checksums/foundation.files" "$foundation" "$context" 8702e83dde8cf0147ea2fd742cbaaa3b9d11cb42155e89ace74e8d9012905f0f
    cp "$recipe/Dockerfile" "$context/"
    if [[ $mode == cann && -n ${CANN_BUILD_CA_FILE:-} ]]; then
        cp -L --preserve=mode,timestamps "$CANN_BUILD_CA_FILE" "$context/build-proxy-root.crt"
        # Insert trust only for the connected foundation stage and remove it before the stage completes.
        awk '
            /^# Optional site CA / {
                print "COPY build-proxy-root.crt /usr/local/share/ca-certificates/slime-a5-build-proxy.crt"
                print "RUN update-ca-certificates"
                next
            }
            /^    cat \/opt\/slime-a5-build\/pip-check.txt$/ {
                print $0 " && \\"
                print "    rm /usr/local/share/ca-certificates/slime-a5-build-proxy.crt && \\"
                print "    update-ca-certificates --fresh"
                next
            }
            { print }
        ' "$recipe/Dockerfile" > "$context/Dockerfile"
    fi
    options=(--network "${CANN_BUILD_NETWORK:-default}")
    for variable in http_proxy https_proxy no_proxy HTTP_PROXY HTTPS_PROXY NO_PROXY; do
        if [[ -n ${!variable:-} ]]; then options+=(--build-arg "$variable"); fi
    done
elif [[ $mode == offline || $mode == pack ]]; then
    if [[ $mode == offline ]] && ! docker image inspect "$pr154" >/dev/null 2>&1; then
        (cd "$main/base" && echo '8d5da1bc321cd16fd5772bf5c3662f937d278ffc297265292f30e2a0c5142a24  pr154-a5-base.tar.gz' | sha256sum -c -)
        docker load -i "$main/base/pr154-a5-base.tar.gz"
    fi
    if [[ $mode == offline ]]; then
        check_image "$pr154" e8b41c0b836610ad1b0e24b76ed7b0f4f6f423db805be446c1ef5051792e60ca
    fi
    start_at 'FROM pr154 AS grpo' "FROM $pr154 AS grpo"
else
    check_image "$grpo" 29d23814fd057a5cc661801858757cdc69fc653785aeb6c922d99f3931430973
    start_at 'FROM grpo AS bridge' "FROM $grpo AS bridge"
fi

if [[ $mode != upgrade ]]; then
    stage_files "$recipe/checksums/baseline.files" "$main/context" "$context/baseline" bc89c90e2ea5cf0134ed89bbc5d7a4359d08be520f1390c98de882fcaf2fbb36
fi
mkdir -p "$context/inputs/wheels" "$context/checksums"
cp "$recipe/checksums/bridge-package.sha256" "$recipe/checksums/inputs.sha256" "$context/checksums/"
cp -R "$recipe/patches" "$context/"
while read -r digest name; do
    src="$bridge/context/$name"
    if [[ $name == MindSpeed-Ops.tar.gz ]]; then src="$bridge/slime-grpo-fla/gdn-fla/$name"; fi
    install -m 0644 "$src" "$context/inputs/$name"
done < "$recipe/checksums/inputs.sha256"
(cd "$context/inputs" && sha256sum -c "$recipe/checksums/inputs.sha256")
if [[ $mode == pack || $mode == pack-cann ]]; then
    [[ ! -e $output && ! -L $output ]] || { echo "Output already exists: $output" >&2; exit 1; }
    mkdir -p "$context/runtime"
    cp -L "$main/deploy.sh" "$main/inside.sh" "$main/check-env.py" "$context/runtime/"
    if [[ $mode == pack ]]; then
        mkdir -p "$context/base"
        cp -L "$main/base/pr154-a5-base.tar.gz" "$context/base/"
        cp "$recipe/portable/"{build.sh,.dockerignore,README.md} "$context/"
    else
        cp "$recipe/portable/README-cann.md" "$context/README.md"
    fi
    cp "$recipe/verify.py" "$context/"
    cp -R "$recipe/versions" "$context/"
    (
        cd "$context"
        find . -type f ! -path ./SHA256SUMS -print0 | LC_ALL=C sort -z | xargs -0 sha256sum > SHA256SUMS
        if [[ $mode == pack ]]; then
            grep -Fxq '8d5da1bc321cd16fd5772bf5c3662f937d278ffc297265292f30e2a0c5142a24  ./base/pr154-a5-base.tar.gz' SHA256SUMS
        fi
    )
    partial=$(mktemp "$(dirname "$output")/.a5-pack.XXXXXXXX")
    trap 'rm -f -- "$partial"; rm -rf -- "$context"' EXIT
    tar -C "$context" -cf "$partial" .
    ln -T -- "$partial" "$output"
    echo "Portable build kit: $output"
    exit 0
fi
docker build "${options[@]}" -t "${IMAGE_TAG:-slime-local:sglang-main-a5-msb6142ca74}" "$context"

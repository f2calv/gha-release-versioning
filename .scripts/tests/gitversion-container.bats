#!/usr/bin/env bats

bats_require_minimum_version 1.5.0
bats_load_library bats-support
bats_load_library bats-assert

setup() {
    SCRIPT="$BATS_TEST_DIRNAME/../gitversion-container.sh"
    export GV_SPEC=6.x
    export GV_CONFIG=GitVersion.yml
    export GITHUB_WORKSPACE="$BATS_TEST_TMPDIR/workspace with spaces"
    export GITHUB_REF=refs/heads/example
    export DOCKER_ARGUMENTS="$BATS_TEST_TMPDIR/docker-arguments"
    unset DOCKER_EXIT_CODE
    mkdir -p "$BATS_TEST_TMPDIR/bin" "$GITHUB_WORKSPACE"
    cat > "$BATS_TEST_TMPDIR/bin/docker" <<'DOCKER'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$@" > "$DOCKER_ARGUMENTS"
if [[ "${DOCKER_EXIT_CODE:-0}" != 0 ]]; then
    echo "container failed" >&2
    exit "$DOCKER_EXIT_CODE"
fi
echo '{"SemVer":"1.2.3"}'
DOCKER
    chmod +x "$BATS_TEST_TMPDIR/bin/docker"
    export PATH="$BATS_TEST_TMPDIR/bin:$PATH"
    cd "$GITHUB_WORKSPACE"
}

@test "v6 configuration uses a compatible pinned image and preserves arguments" {
    run bash "$SCRIPT"
    assert_success
    run cat "$DOCKER_ARGUMENTS"
    assert_line --index 3 "$GITHUB_WORKSPACE:/repo"
    assert_line --index 7 "GITHUB_REF=$GITHUB_REF"
    assert_line --index 8 "gittools/gitversion:6.8.2"
    assert_line --index 10 "/nofetch"
    assert_line --index 12 "/repo/GitVersion.yml"
    run cat GitVersion.json
    assert_output '{"SemVer":"1.2.3"}'
}

@test "v5 configuration retains its supported image" {
    export GV_SPEC=5.x
    run bash "$SCRIPT"
    assert_success
    run cat "$DOCKER_ARGUMENTS"
    assert_line --index 8 "gittools/gitversion:5.12.0"
}

@test "container failure propagates without publishing JSON output" {
    export DOCKER_EXIT_CODE=23
    run bash "$SCRIPT"
    assert_failure 23
    [[ ! -e GitVersion.json ]]
}

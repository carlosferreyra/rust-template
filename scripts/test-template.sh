#!/usr/bin/env bash
set -euo pipefail

# Git hooks and aliases set variables that would point the checks below at another repository.
unset $(git rev-parse --local-env-vars)
# The user's configuration could run hooks, signing programs, or credential helpers.
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_ATTR_NOSYSTEM=1
# Git reads the user's ignore file even so, which could hide unexpected files from `git status`.
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.excludesFile GIT_CONFIG_VALUE_0=/dev/null

template_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
destination=$(mktemp -d)
trap 'rm -rf "$destination"' EXIT

generate_project() {
  local name=$1
  local license=${2:-MIT}
  cargo generate \
    --path "$template_root" \
    --name "$name" \
    --destination "$destination" \
    --allow-commands \
    --define github_username=smoke-user \
    --define author_name="Smoke Test" \
    --define author_email=smoke@example.com \
    --define project_description="Generated smoke test" \
    --define "license=$license"
}

generate_project template-fixture

project="$destination/template-fixture"
cd "$project"

test -d crates/template-fixture
test -d tools/xtask
test ! -e crates/xtask
test ! -e crates/template-fixture-core
test ! -e crates/template-fixture-cli
test ! -e .github
test ! -e .config
test ! -e docs
test ! -e scripts
test ! -e CONTEXT.md
test ! -e CONTRIBUTING.md
test ! -e crates/README.md
test ! -e deny.toml
test ! -e typos.toml
test -f .cargo/config.toml
test -f AGENTS.md
cmp AGENTS.md "$template_root/AGENTS.md"
test -f LICENSE
grep -Eq '^Copyright \(c\) [0-9]{4} Smoke Test$' LICENSE
test ! -e hooks/licenses
test ! -e _fetch_license.py
grep -Eq '^xtask = "run --package xtask --"$' .cargo/config.toml
grep -Fq '## Grow the workspace' README.md
grep -Fq 'semantic crate names' README.md
placeholder_matches=$(find . -type f \
  ! -path './Cargo.lock' \
  ! -path './tools/xtask/src/scaffold/*' \
  ! -path './tools/xtask/assets/*' \
  -exec grep -EH '\{\{[^}]+\}\}' {} + | grep -Ev '\$\{\{' || true)
if [ -n "$placeholder_matches" ]; then
  printf '%s\n' "$placeholder_matches"
  echo "unresolved template placeholder found" >&2
  exit 1
fi

cargo xtask --help
(
  cd crates/template-fixture
  cargo xtask --help
)
python3 "$template_root/scripts/test-obligations.py" template-fixture library
cargo xtask check
cargo xtask test
cargo xtask build

# Library releases use cargo-release without forcing binary distribution.
cargo xtask release init
test -f release.toml
test -f CHANGELOG.md
test ! -e dist-workspace.toml
test ! -e .github/workflows/release.yml
printf '\n## 0.1.0\n\nExisting release history.\n' >> CHANGELOG.md
cp CHANGELOG.md "$destination/changelog-before.md"
cargo xtask release init
cmp CHANGELOG.md "$destination/changelog-before.md"
printf '# User-owned changelog\n\nPreserve this history too.\n' > CHANGELOG.md
cp CHANGELOG.md "$destination/changelog-before.md"
cargo xtask release init
cmp CHANGELOG.md "$destination/changelog-before.md"
if cargo xtask release plan; then
  echo "library-only dist plan unexpectedly succeeded" >&2
  exit 1
fi

# Semantic library crates inherit the workspace version through one root entry.
perl -pi -e 's/version      = "0\.0\.0"/version      = "1.2.3"/' Cargo.toml
cargo xtask add resolver
cargo xtask add resolver
python3 "$template_root/scripts/test-obligations.py" template-fixture-resolver library
cp crates/template-fixture-resolver/src/lib.rs "$destination/resolver-before.rs"
cp Cargo.toml "$destination/manifest-before.toml"
if cargo xtask add resolver; then
  echo "completed tests unexpectedly overwritten" >&2
  exit 1
fi
cmp crates/template-fixture-resolver/src/lib.rs "$destination/resolver-before.rs"
cmp Cargo.toml "$destination/manifest-before.toml"
cargo xtask add client --private
python3 "$template_root/scripts/test-obligations.py" template-fixture-client library
grep -Fq 'template-fixture-resolver = { path = "crates/template-fixture-resolver", version = "1.2.3" }' Cargo.toml
cargo xtask check

# Standalone private binaries are not workspace dependencies until another crate uses them.
cargo xtask add worker --bin --private
python3 "$template_root/scripts/test-obligations.py" template-fixture-worker binary
if grep -Fq 'template-fixture-worker =' Cargo.toml; then
  echo "private standalone binary unexpectedly registered as a workspace dependency" >&2
  exit 1
fi

# The default companion CLI keeps the primary public library dependency-free.
cp crates/template-fixture/Cargo.toml "$destination/public-manifest-before.toml"
cp crates/template-fixture/src/lib.rs "$destination/public-lib-before.rs"
cargo xtask init cli
cmp crates/template-fixture/Cargo.toml "$destination/public-manifest-before.toml"
cmp crates/template-fixture/src/lib.rs "$destination/public-lib-before.rs"
test -f crates/template-fixture-cli/src/main.rs
if cargo tree --package template-fixture | grep -q 'clap'; then
  echo "companion CLI leaked Clap into the primary library" >&2
  exit 1
fi
cargo xtask check
cargo run --package template-fixture-cli -- --version
cargo run --package template-fixture-cli -- hello smoke

# Scaffolds are idempotent.
before=$(git status --porcelain=v1)
cargo xtask init cli
after=$(git status --porcelain=v1)
test "$before" = "$after"

python3 "$template_root/scripts/test-obligations.py" template-fixture-cli library
cargo test --workspace
if command -v cargo-nextest >/dev/null 2>&1; then
  cargo xtask test --nextest
fi

# Optional repository capabilities appear only when requested.
# Every destination is checked before any files are written, even for dry runs.
mkdir typos.toml
for mode in --dry-run execute; do
  flag=""
  if [ "$mode" = --dry-run ]; then flag=--dry-run; fi
  if cargo xtask init ci --preset full ${flag:+"$flag"}; then
    echo "directory at managed file destination unexpectedly accepted" >&2
    exit 1
  fi
  test ! -e .github
  test ! -e deny.toml
done
rmdir typos.toml
printf 'user-owned parent path\n' > .github
for mode in --dry-run execute; do
  flag=""
  if [ "$mode" = --dry-run ]; then flag=--dry-run; fi
  if cargo xtask init ci --preset full ${flag:+"$flag"}; then
    echo "file at managed parent destination unexpectedly accepted" >&2
    exit 1
  fi
  test ! -e deny.toml
  grep -Fq 'user-owned parent path' .github
done
rm .github
cargo xtask init ci
test -f .github/workflows/ci.yml
cargo xtask init ci --preset full
test -f .github/workflows/ci.yml
test -f deny.toml
test -f typos.toml
grep -Fq '${{ github.ref }}' .github/workflows/ci.yml
python3 - <<'PY'
from pathlib import Path
import tomllib

registry = tomllib.loads(Path('tools/xtask/assets/tooling.toml').read_text())
ci = Path('.github/workflows/ci.yml').read_text()
audit = Path('.github/workflows/audit.yml').read_text()
for name in ['checkout', 'setup-rust', 'install']:
    assert registry['actions'][name] in ci
assert registry['actions']['checkout'] in audit
assert registry['actions']['audit'] in audit
assert 'tool: cargo-deny,typos-cli' in ci
PY
python3 "$template_root/scripts/test-tools.py" "$project"
cargo xtask init docs
test -f CONTRIBUTING.md
test -f crates/README.md
grep -Fq 'Targets:' crates/README.md
cargo xtask init agents --claude
test -f AGENTS.md
test -f CLAUDE.md
cmp AGENTS.md "$template_root/AGENTS.md"
before=$(git status --porcelain=v1)
cargo xtask init agents --claude
after=$(git status --porcelain=v1)
test "$before" = "$after"

# Agent scaffolding must preserve customized project instructions.
rm AGENTS.md
cargo xtask init agents
cmp AGENTS.md "$template_root/AGENTS.md"
printf '\nProject-specific instructions.\n' >> AGENTS.md
cp AGENTS.md "$destination/agents-before.md"
if cargo xtask init agents; then
  echo "customized agent instructions unexpectedly accepted for replacement" >&2
  exit 1
fi
cmp AGENTS.md "$destination/agents-before.md"
cp "$template_root/AGENTS.md" AGENTS.md

# Reruns update untouched generated files but never overwrite customized ones.
assert_preserves_customization() {
  local file=$1
  shift
  cp "$file" "$destination/generated"
  printf '# Project customization\n' >> "$file"
  cp "$file" "$destination/customized"
  if cargo xtask "$@"; then
    echo "customized $file unexpectedly accepted for replacement" >&2
    exit 1
  fi
  cmp "$file" "$destination/customized"
  mv "$destination/generated" "$file"
}
for file in .github/workflows/ci.yml .github/workflows/audit.yml .github/dependabot.yml deny.toml typos.toml; do
  assert_preserves_customization "$file" init ci --preset full
done
for file in CONTRIBUTING.md crates/README.md; do
  assert_preserves_customization "$file" init docs
done
for file in AGENTS.md CLAUDE.md; do
  assert_preserves_customization "$file" init agents --claude
done
assert_preserves_customization release.toml release init
cp crates/template-fixture/Cargo.toml "$destination/manifest-before.toml"
perl -pi -e 's/"xtask", "release", "changelog"/"xtask", "custom-changelog"/' crates/template-fixture/Cargo.toml
cp crates/template-fixture/Cargo.toml "$destination/customized"
grep -Fq custom-changelog "$destination/customized"
if cargo xtask release init 2> "$destination/hook-error"; then
  echo "customized release hook unexpectedly accepted for replacement" >&2
  exit 1
fi
grep -Fq 'has a customized pre-release-hook' "$destination/hook-error"
cmp crates/template-fixture/Cargo.toml "$destination/customized"
# Comments and formatting inside an equivalent hook are kept too.
perl -pe 's/\["cargo", "xtask", "release"/[\n  # Project note\n  "cargo", "xtask", "release"/' "$destination/manifest-before.toml" > crates/template-fixture/Cargo.toml
grep -Fq '# Project note' crates/template-fixture/Cargo.toml
cargo xtask release init
grep -Fq '# Project note' crates/template-fixture/Cargo.toml
mv "$destination/manifest-before.toml" crates/template-fixture/Cargo.toml

# CRLF checkouts of untouched files and bundled assets are not customizations.
perl -pi -e 's/\r?\n/\r\n/' CLAUDE.md tools/xtask/assets/scaffold/ci/dependabot.yml
cargo xtask init agents --claude
cargo xtask init ci --preset full
cargo xtask init ci --preset full
perl -pi -e 's/\r\n/\n/' tools/xtask/assets/scaffold/ci/dependabot.yml
cp crates/README.md "$destination/index-before.md"
cargo xtask add indexed
cargo xtask init docs
grep -Fq 'template-fixture-indexed' crates/README.md
if cmp -s crates/README.md "$destination/index-before.md"; then
  echo "untouched crate index was not updated" >&2
  exit 1
fi

# Dry runs report changes without writing them.
cargo xtask add dry-run-only --dry-run
test ! -e crates/template-fixture-dry-run-only

before=$(git status --porcelain=v1)
if cargo xtask add Invalid_Name; then
  echo "invalid semantic name unexpectedly succeeded" >&2
  exit 1
fi
after=$(git status --porcelain=v1)
test "$before" = "$after"

cargo xtask doctor
cargo xtask check

# The explicit primary mode follows the uv-like composition shape.
generate_project primary
primary_project="$destination/primary"
cd "$primary_project"
cargo xtask init cli --entrypoint primary
python3 "$template_root/scripts/test-obligations.py" primary library
python3 "$template_root/scripts/test-obligations.py" primary-cli library
test -f crates/primary/src/bin/primary.rs
grep -Fq 'primary-cli = { path = "crates/primary-cli", version = "0.0.0" }' Cargo.toml
grep -Fq 'primary-cli = { workspace = true }' crates/primary/Cargo.toml
grep -Fq 'clap = { workspace = true }' crates/primary/Cargo.toml
cargo xtask check
cargo run --package primary -- --version
cargo run --package primary -- hello smoke
cargo package --workspace --allow-dirty --no-verify

# Exercise upgrades, failure paths, and bundled licenses with mocked upstreams.
python3 "$template_root/scripts/test-generation.py"
python3 "$template_root/scripts/test-git-isolation.py"

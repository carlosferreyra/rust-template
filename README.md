# {{project-name}}

> {{project_description}}

This is a minimal Cargo workspace. It starts with one dependency-free primary
crate and private repository automation; it does not assume a domain structure
for you.

`AGENTS.md` guides coding agents through the workspace CLI, scaffolding, and
verification commands. It is included in every generated project.

## Develop

```sh
cargo xtask check
cargo xtask test
cargo xtask build
cargo xtask --help
```

## Grow the workspace

Use project-prefixed semantic crate names, inspired by uv's ownership model:

```sh
cargo xtask add workspace
cargo xtask add resolver
cargo xtask add client --private
```

Those examples are illustrative. Choose a noun from your own domain; do not
copy uv's Python-specific crate names.

Avoid generic buckets such as `core`, `common`, `shared`, `utils`, and `misc`.
A CLI command or a Cargo feature is not automatically a crate either. Keep
behavior inside the primary crate first, then extract a crate when it owns a
coherent responsibility, gives callers a smaller interface than its
implementation, and improves locality for changes and tests.

Use `types` only for a shared vocabulary or trait that prevents a real
dependency cycle. Use `dispatch` only when multiple domain modules need a
dedicated orchestration module. One adapter is a hypothetical seam; introduce
an adapter seam when behavior actually varies.

An application can eventually grow toward this shape without pre-generating it:

```text
{{project-name}}                 # entry/composition package
├── {{project-name}}-cli         # command grammar and parsing
├── {{project-name}}-workspace   # workspace model
├── {{project-name}}-resolver    # domain behavior
└── {{project-name}}-client      # external adapter
```

The entry/composition package may depend on many product crates. Domain crates
must not depend on the entrypoint or CLI. When one product crate depends on
another, declare it once under root `[workspace.dependencies]` and use
`{ workspace = true }` from the member manifest. External dependency versions
are also declared at the workspace root; `xtask` and optional CLI crates inherit
them. The primary library remains independent of Clap.

## Add a CLI

```sh
# Keep a public library independent of Clap. This is the default.
cargo xtask init cli --entrypoint companion

# Use the primary crate as an uv-like application composition package.
cargo xtask init cli --entrypoint primary
```

Both modes create `{{project-name}}-cli` for the command model. The companion
mode owns the executable in that private package; the primary mode adds a thin
binary wrapper to the primary package and makes the CLI crate publishable.
Publish the CLI crate before the primary package when releasing to crates.io.

## More capabilities

```sh
cargo xtask init ci
cargo xtask init docs
cargo xtask init agents --claude
cargo xtask add <semantic-name> --dry-run
```

## Update development tools

This project was generated with current stable dependency releases and GitHub
action tags. Its `Cargo.toml`, `Cargo.lock`, and bundled action registry record
that generation's choices. Adding CI later uses those recorded action tags.
`cargo xtask init ci --preset full` adds weekly Dependabot checks for Cargo
dependencies and GitHub Actions. Major dependency upgrades can require code changes.

```sh
cargo xtask tools all
```

Sync updates Rust's `stable` toolchain, Clippy, and rustfmt, then installs the
latest stable releases of the selected tools under `.xtask/tools`. Use `test`,
`coverage`, `ci`, or `release` instead of `all` to update one group. Existing
working local or global tools remain usable between syncs; other commands do
not install or upgrade tools implicitly. Sync requires network access and may
change tool behavior as new releases become available.

Scaffolds are explicit, idempotent, and refuse to overwrite files
you own or have customized. Generated projects are snapshots: template updates are not
applied automatically.

## Test examples

Every library starts with three intentionally failing examples: an inline unit
test, a public API integration test in `tests/integration.rs`, and a documentation
test in the crate docs. Replace each `TEST_OBLIGATION` line with meaningful domain
assertions; the surrounding code demonstrates the relevant API and test scope.
Binary-only crates get unit and end-to-end integration examples in `tests/e2e.rs`;
Cargo does not run documentation tests for binary-only targets. CLI scaffolding
adds all three library examples plus an end-to-end test in the executable's package.

Run `cargo test --no-fail-fast` to see every outstanding example. Plain `cargo test`
discovers all workspace crates but may stop after the first failing test target.
`cargo xtask test`, `build`, and `ci` also fail until the obligations are completed.

Use `cargo xtask add <name>` for crates, `cargo xtask init` for optional capabilities,
and `cargo xtask tools [group]` to sync tools. The previous `scaffold` and
`tools sync` commands remain accepted as hidden compatibility forms.

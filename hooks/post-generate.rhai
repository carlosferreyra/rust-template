// Reject incompatible current releases before reporting generation success.
system::command("cargo", ["+stable", "check", "--workspace", "--all-targets", "--target-dir", ".generation-target"]);
file::delete(".generation-target");

// ---------------------------------------------------------------------------
// Next-step instructions
// ---------------------------------------------------------------------------
print("");
print("✓  scaffolded successfully.");
print("");
print("   Run these commands to finish setup:");
print("");
print("   cd <project-name>");
print("   git add -A && git commit -m 'chore: initial scaffold'");
print("   gh repo create <name> --source=. --push");
print("");
print("   Development:");
print("   Replace TEST_OBLIGATION examples with domain tests; cargo test intentionally starts red.");
print("   cargo xtask check          — fmt + check + clippy");
print("   cargo xtask test           — check + test suite");
print("   cargo xtask test <filter>  — scoped test run");
print("   cargo xtask build          — test + release build");
print("   cargo xtask add <semantic-name>  — add a responsibility crate");
print("   cargo xtask init cli                     — add a companion CLI");
print("   cargo xtask init cli --entrypoint primary — make the primary crate the CLI");
print("   cargo xtask init ci            — add lean CI");
print("   cargo xtask doctor                  — inspect optional tools");
print("");
print("   Optional release tooling:");
print("   cargo xtask tools release");
print("   cargo xtask release init");
print("   cargo xtask release prepare");
print("");
print("   Re-generate non-interactively (every prompt has a `-d key=value` flag):");
print("   cargo generate --git ... --allow-commands \\");
print("     --name <name> -d github_username=<u> -d author_name=\"...\" \\");
print("     -d author_email=... -d project_description=\"...\" \\");
print("     -d license=MIT");

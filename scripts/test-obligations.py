#!/usr/bin/env python3
"""Prove scaffold obligations fail, then complete examples in a disposable fixture."""

from pathlib import Path
import subprocess
import sys


def run(*arguments):
    return subprocess.run(arguments, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)


def assert_obligation_failure(result):
    assert result.returncode != 0, result.stdout
    assert "TEST_OBLIGATION:" in result.stdout, result.stdout
    assert "test result: FAILED" in result.stdout, result.stdout
    assert "could not compile" not in result.stdout, result.stdout


def main():
    package, kind = sys.argv[1:]
    directory = Path("crates") / package
    targets = ["--lib", "--test=integration", "--doc"] if kind == "library" else ["--bin=" + package, "--test=e2e"]
    # Ordinary cargo test must discover the crate without --workspace.
    result = run("cargo", "test")
    assert_obligation_failure(result)
    if package == "template-fixture":
        # These composite commands must propagate the intentional test failure.
        for command in ["test", "build", "ci"]:
            result = run("cargo", "xtask", command)
            assert_obligation_failure(result)
    for target in targets:
        result = run("cargo", "test", "-p", package, target)
        assert_obligation_failure(result)
    if (directory / "tests/e2e.rs").exists() and kind == "library":
        result = run("cargo", "test", "-p", package, "--test=e2e")
        assert_obligation_failure(result)
    for path in directory.rglob("*.rs"):
        source = path.read_text()
        if "TEST_OBLIGATION:" in source:
            path.write_text("\n".join(line for line in source.splitlines() if "TEST_OBLIGATION:" not in line) + "\n")
    result = run("cargo", "test", "-p", package)
    assert result.returncode == 0, result.stdout
    print(f"Verified {package}: discovered failing obligations, completed examples pass")


if __name__ == "__main__":
    main()

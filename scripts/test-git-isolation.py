#!/usr/bin/env python3
"""Check that test-template.sh ignores inherited Git variables and the user's Git configuration.

Like the rest of the suite, this needs Bash and executable scripts, so it does not run on native
Windows. System-wide Git configuration is disabled but not simulated here.
"""

import os
from pathlib import Path
from shlex import quote
import subprocess
import tempfile


SCRIPT = Path(__file__).resolve().with_name("test-template.sh")
CLEAN = {name: value for name, value in os.environ.items() if not name.startswith("GIT_")}
# This script's own fixtures must not run the user's hooks or signing programs either.
ISOLATED = CLEAN | {"GIT_CONFIG_NOSYSTEM": "1", "GIT_CONFIG_GLOBAL": os.devnull, "GIT_ATTR_NOSYSTEM": "1"}

# The scripts written below read their paths from the environment, so no path is parsed as shell code.
# A failed `cd` must stop them, or they would act on the caller's repository.
PREFIX = "template's isolation-"


def git(repository, *arguments):
    return subprocess.run(["git", "-c", "user.name=Test", "-c", "user.email=test@example.com",
                           "-c", "commit.gpgsign=false", *arguments],
                          cwd=repository, env=ISOLATED, check=True, capture_output=True, text=True).stdout


def snapshot(repository):
    return {path.relative_to(repository): path.read_bytes()
            for path in repository.rglob("*") if path.is_file()}


def user_setup(directory):
    """Create a home whose Git configuration runs harmless programs that record their names."""
    home, ran = directory / "home", directory / "ran"
    hooks = home / "hooks"
    hooks.mkdir(parents=True)
    for name in ["pre-commit", "commit-msg", "post-commit", "post-index-change", "reference-transaction",
                 "fsmonitor", "sign", "credential"]:
        (hooks / name).write_text(f'#!/bin/sh\necho {name} >> "$ISOLATION_TEST_RAN"\n')
        (hooks / name).chmod(0o755)
    # Git runs the file system monitor and credential helper through a shell, the others directly.
    for name, value in [("core.hooksPath", str(hooks)), ("core.fsmonitor", quote(str(hooks / "fsmonitor"))),
                        ("commit.gpgSign", "true"), ("gpg.program", str(hooks / "sign")),
                        ("credential.helper", "!" + quote(str(hooks / "credential")))]:
        git(home, "config", "--file", str(home / ".gitconfig"), name, value)
    # Git reads this file by default, even without any configuration.
    (home / ".config/git").mkdir(parents=True)
    (home / ".config/git/ignore").write_text("unexpected.txt\n")
    return {"HOME": str(home), "XDG_CONFIG_HOME": str(home / ".config"), "ISOLATION_TEST_RAN": str(ran)}, ran


def programs(ran):
    return sorted(set(ran.read_text().split())) if ran.exists() else []


def main():
    """The suite's before/after `git status` checks must inspect the generated project."""
    with tempfile.TemporaryDirectory(prefix=PREFIX) as directory:
        directory = Path(directory).resolve()
        project, other, binaries = (directory / name for name in ["project", "other", "bin"])
        for path in [project, other, binaries]:
            path.mkdir()
        git(project, "init", "--quiet")
        git(other, "init", "--quiet")
        (project / "unexpected.txt").write_text("a write the suite must notice\n")
        (other / "staged.txt").write_text("staged\n")
        git(other, "add", "staged.txt")
        before = snapshot(other)
        user, ran = user_setup(directory)
        # Stand in for the suite's first command, report what Git sees there, and stop the suite.
        seen = directory / "seen"
        cargo = binaries / "cargo"
        cargo.write_text(r"""#!/bin/sh
cd "$ISOLATION_TEST_PROJECT" || exit 1
git status --porcelain=v1 > "$ISOLATION_TEST_SEEN"
git -c user.name=Test -c user.email=test@example.com commit --quiet --allow-empty --message probe
printf 'protocol=https\nhost=example.invalid\n\n' | GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=true git credential fill
exit 1
""")
        cargo.chmod(0o755)
        result = subprocess.run(["bash", str(SCRIPT)], capture_output=True, text=True,
                                env=CLEAN | user | {"PATH": f"{binaries}{os.pathsep}{os.environ['PATH']}",
                                             "ISOLATION_TEST_PROJECT": str(project),
                                             "ISOLATION_TEST_SEEN": str(seen),
                                             "GIT_DIR": str(other / ".git"), "GIT_WORK_TREE": str(other),
                                             "GIT_INDEX_FILE": str(other / ".git/index")})
        assert seen.exists(), result.stdout + result.stderr
        assert seen.read_text() == "?? unexpected.txt\n", \
            f"test-template.sh missed an unexpected write or checked another repository: {seen.read_text()!r}"
        assert snapshot(other) == before, "test-template.sh changed another repository"
        assert not programs(ran), f"test-template.sh ran the user's Git programs: {programs(ran)}"
    print("The template suite ignored inherited Git variables and the user's Git configuration.")


if __name__ == "__main__":
    main()

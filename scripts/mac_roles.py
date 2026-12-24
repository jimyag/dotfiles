"""Select sections of the existing Mac manifests without applying dotfiles."""

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path

HOME = Path(__file__).resolve().parents[1] / "home"


def sections(path):
    role = None
    for line in path.read_text().splitlines():
        if line.startswith("# role: "):
            role = line.removeprefix("# role: ").strip()
        elif line and not line.startswith("#"):
            if not role:
                raise ValueError(f"Missing role in {path}: {line}")
            yield role, line


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--install", action="store_true", help="install the selected tools")
    parser.add_argument("roles", help="comma-separated role names")
    args = parser.parse_args()
    jd = HOME / "dot_config/jd"
    manifests = [list(sections(path)) for path in (jd / "macos-tools", jd / "npm-tools", HOME / "Brewfile")]
    available = {role for manifest in manifests for role, _ in manifest}
    selected = set(args.roles.split(","))
    if "workstation" in selected:
        selected.remove("workstation")
        selected.update(available - {"extras", "printing", "personal"})
    if not selected <= available:
        parser.error("choose workstation or " + ", ".join(sorted(available)))

    cli, node, apps = [[line for role, line in m if role in selected] for m in manifests]
    if "developer" in selected:
        cli.insert(0, "go")
    if args.install:
        if sys.platform != "darwin":
            parser.error("Mac installation requires macOS")
        required = ["brew"]
        if cli or node:
            required.append("jd")
        if node:
            required.extend(["node", "npm"])
        for tool in required:
            if not shutil.which(tool):
                parser.error(f"{tool} is required for the selected roles")
        os.environ.update(HOMEBREW_NO_AUTO_UPDATE="1", HOMEBREW_NO_INSTALL_UPGRADE="1")

    for line in cli + node:
        name, *method = line.split()
        cmd = ["jd", name] + (["--method", *method] if method else [])
        print(*cmd, flush=True)
        if args.install:
            subprocess.run(cmd, check=True)
    if apps:
        print(*apps, sep="\n", flush=True)
        if args.install:
            subprocess.run(
                ["brew", "bundle", "install", "--no-upgrade", "--file=-"],
                input="\n".join(apps) + "\n",
                text=True,
                check=True,
            )


if __name__ == "__main__":
    main()

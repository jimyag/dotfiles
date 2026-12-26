"""Manage a public Home Manager profile without the private repository."""

import argparse
import os
import pwd
import re
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HOME = Path.home()
STATE = Path(os.environ.get("XDG_STATE_HOME", HOME / ".local/state"))
CURRENT = STATE / "home-manager/gcroots/current-home"
PROFILE = STATE / "nix/profiles/home-manager"
MARKER = ".config/dotfiles/profile"


def public(generation):
    return (generation / "home-files" / MARKER).is_file()


def previous():
    match = re.fullmatch(r"home-manager-(\d+)-link", PROFILE.readlink().name)
    if not match:
        raise SystemExit("Unexpected Home Manager profile link")
    number = int(match[1])
    generations = {
        int(m[1]): link for link in PROFILE.parent.glob("home-manager-*-link")
        if (m := re.fullmatch(r"home-manager-(\d+)-link", link.name)) and int(m[1]) < number
    }
    if not generations or not public(generations[max(generations)]):
        raise SystemExit("No previous public generation to roll back to")
    return generations[max(generations)].resolve(strict=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("build", "diff", "switch", "verify", "rollback"))
    parser.add_argument("--profile", default="server", choices=("server", "developer", "base", "desktop"))
    args = parser.parse_args()
    if os.getuid() == 0:
        parser.error("Run as the target user")
    os.chdir(ROOT)
    account = pwd.getpwuid(os.getuid())
    os.environ.update(USER=account.pw_name, DOTFILES_PROFILE=args.profile)
    if args.action in ("switch", "rollback"):
        if HOME != Path(account.pw_dir):
            parser.error("Unexpected home directory")
        if any(os.path.lexists(p) for p in (CURRENT, PROFILE)):
            if not public(CURRENT) or CURRENT.resolve() != PROFILE.resolve():
                parser.error("Unrelated or inconsistent Home Manager generation")
    if args.action == "rollback":
        if not public(CURRENT):
            parser.error("No public generation to roll back")
        old = CURRENT.resolve(strict=True)
        target = previous()
        subprocess.run([target / "activate"], env=dict(os.environ, DRY_RUN="1"), check=True)
        try:
            subprocess.run([old / "home-path/bin/home-manager", "switch", "--rollback"], check=True)
            if CURRENT.resolve() != target or PROFILE.resolve() != target:
                raise RuntimeError("Unexpected Home Manager rollback target")
        except (subprocess.CalledProcessError, RuntimeError, KeyboardInterrupt):
            subprocess.run([old / "activate"], check=True)
            raise
        return
    expr = """
      let flake = builtins.getFlake ("git+file://" + toString ./.);
      in (flake.lib.mkHome {
        system = builtins.currentSystem;
        username = builtins.getEnv "USER";
        homeDirectory = builtins.getEnv "HOME";
        profile = builtins.getEnv "DOTFILES_PROFILE";
      }).activationPackage
    """
    command = ["nix", "--extra-experimental-features", "nix-command flakes", "build",
               "--no-link", "--print-out-paths", "--impure", "--expr", expr]
    generation = Path(subprocess.check_output(command, text=True).strip())
    print(generation, flush=True)
    if args.action == "build":
        return
    if args.action in ("diff", "switch"):
        subprocess.run([generation / "activate"], env=dict(os.environ, DRY_RUN="1"), check=True)
    if args.action == "diff":
        return
    if args.action == "switch":
        subprocess.run([generation / "activate"], check=True)
    if CURRENT.resolve() != generation or PROFILE.resolve() != generation:
        raise SystemExit("Active generation does not match the requested profile")
    files = (generation / "home-files").resolve()
    for path in files.rglob("*"):
        if path.is_symlink() or path.is_file():
            dest = HOME / path.relative_to(files)
            if not dest.is_symlink() or dest.resolve(strict=True) != path.resolve(strict=True):
                raise SystemExit(f"Unexpected Home Manager target: {dest}")
    print("Public Home Manager profile verified")


if __name__ == "__main__":
    main()

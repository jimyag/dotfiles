"""Manage a public Home Manager profile without the private repository."""

import argparse
import os
import pwd
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HOME = Path.home()
STATE = Path(os.environ.get("XDG_STATE_HOME", HOME / ".local/state"))
CURRENT = STATE / "home-manager/gcroots/current-home"
MARKER = ".config/dotfiles/profile"


def public(generation):
    return (generation / "home-files" / MARKER).is_file()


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
        if CURRENT.is_symlink() and not public(CURRENT):
            parser.error("An unrelated Home Manager generation is active")
    if args.action == "rollback":
        if not public(CURRENT):
            parser.error("No public generation to roll back")
        subprocess.run([CURRENT / "home-path/bin/home-manager", "switch", "--rollback"], check=True)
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
    if CURRENT.resolve() != generation:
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

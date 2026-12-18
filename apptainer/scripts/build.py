#!/usr/bin/env python3
"""Build SIF images from the repository's Docker Bake targets."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile
import tomllib

ROOT = Path(__file__).resolve().parents[1]
BAKE = ["docker", "buildx", "bake"]


def main():
    with (ROOT / "images.toml").open("rb") as stream:
        images = tomllib.load(stream)
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("targets", nargs="*", help=", ".join(images))
    parser.add_argument("--all", action="store_true", help="build all configured images")
    parser.add_argument("--local", action="store_true", help="reuse local Docker tags")
    parser.add_argument("--force", action="store_true", help="replace existing SIF files")
    parser.add_argument("--output-dir", type=Path, default=ROOT / "output")
    args = parser.parse_args()
    if args.all == bool(args.targets):
        parser.error("specify targets or --all")
    targets = list(images) if args.all else list(dict.fromkeys(args.targets))
    for name in targets:
        if name not in images:
            parser.error(f"unknown target: {name}")

    plan = subprocess.check_output([*BAKE, "--print", *targets], cwd=ROOT.parent)
    resolved = json.loads(plan)["target"]
    jobs = []
    for name in targets:
        tag = resolved[name]["tags"][0]
        config = images[name]
        suffix = "_" + tag.rsplit(":", 1)[-1] if config.get("versioned") else ""
        output = args.output_dir / f"{name}{suffix}.sif"
        if output.exists() and not args.force:
            parser.error(f"{output} exists (use --force to replace)")
        source = f"docker-daemon:{tag}"
        options = []
        if "definition" in config:
            source = ROOT / "defs" / config["definition"]
            options = ["--build-arg", f"image={tag}"]
        jobs.append((output, options, source))

    args.output_dir.mkdir(parents=True, exist_ok=True)
    if not args.local:
        subprocess.run([*BAKE, "--load", *targets], cwd=ROOT.parent, check=True)
    for output, options, source in jobs:
        with tempfile.TemporaryDirectory(dir=args.output_dir) as tmp:
            staged = Path(tmp) / output.name
            cmd = ["apptainer", "build", "--disable-cache"]
            subprocess.run([*cmd, *options, staged, source], check=True)
            if args.force:
                staged.replace(output)
            else:
                output.hardlink_to(staged)
            print(output, flush=True)


if __name__ == "__main__":
    main()

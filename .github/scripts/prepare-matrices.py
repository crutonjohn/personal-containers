#!/usr/bin/env python3
"""Compute the build matrices for the build workflow.

Usage: prepare-matrices.py <apps> [--force]

  <apps>   "all" or a comma-separated list of app directory names under ./apps
  --force  build even if the upstream version is already published

Prints JSON: {"images": [...], "builds": [...]}
  images: one entry per image (used by the merge job)
  builds: one entry per image + platform (used by the build job)
"""
import json
import os
import subprocess
import sys

import yaml

APPS_DIR = "./apps"
REGISTRY = f"ghcr.io/{os.environ.get('GITHUB_REPOSITORY_OWNER', 'crutonjohn').lower()}"

# Native GitHub-hosted runners per platform (no QEMU emulation).
RUNNERS = {
    "linux/amd64": "ubuntu-24.04",
    "linux/arm64": "ubuntu-24.04-arm",
}


def log(msg):
    print(msg, file=sys.stderr)


def load_metadata(app_dir):
    for name in ("metadata.yaml", "metadata.json"):
        path = os.path.join(app_dir, name)
        if os.path.isfile(path):
            with open(path) as f:
                # JSON is a subset of YAML
                return yaml.safe_load(f)
    return None


def get_latest_version(app_dir, channel):
    for script in (
        os.path.join(app_dir, "ci", "latest.sh"),
        os.path.join(app_dir, channel, "latest.sh"),
    ):
        if os.path.isfile(script):
            out = subprocess.check_output(["bash", script, channel], text=True).strip()
            return out if out and out != "null" else None
    return None


def is_published(image, version):
    """True if <image>:<version> already exists in the registry."""
    result = subprocess.run(
        ["docker", "manifest", "inspect", f"{REGISTRY}/{image}:{version}"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return result.returncode == 0


def build_app(app, force):
    app_dir = os.path.join(APPS_DIR, app)
    meta = load_metadata(app_dir)
    if meta is None:
        log(f"::warning::{app}: no metadata file, skipping")
        return [], []

    images, builds = [], []
    for channel in meta["channels"]:
        cname = channel["name"]
        name = meta["app"] if channel.get("stable", False) else f"{meta['app']}-{cname}"

        version = get_latest_version(app_dir, cname)
        if not version:
            log(f"::warning::{name}: could not determine latest version, skipping")
            continue

        if not force and is_published(name, version):
            log(f"{name}: {version} already published, skipping")
            continue
        log(f"{name}: building {version}")

        tags = ["rolling", version]
        if meta.get("semver", False):
            parts = version.split(".")[:-1]
            while parts:
                tags.append(".".join(parts))
                parts = parts[:-1]

        channel_dockerfile = os.path.join(app_dir, cname, "Dockerfile")
        if os.path.isfile(channel_dockerfile):
            dockerfile = channel_dockerfile
            goss_config = os.path.join(app_dir, cname, "goss.yaml")
        else:
            dockerfile = os.path.join(app_dir, "Dockerfile")
            goss_config = os.path.join(app_dir, "ci", "goss.yaml")

        tests = channel.get("tests", {})
        platforms = channel["platforms"]
        images.append({"name": name, "version": version, "tags": tags, "platforms": platforms})
        for platform in platforms:
            builds.append({
                "name": name,
                "version": version,
                "channel": cname,
                "platform": platform,
                "arch": platform.split("/")[1],
                "runner": RUNNERS[platform],
                "dockerfile": dockerfile,
                "goss_config": goss_config,
                "goss_args": "tail -f /dev/null" if tests.get("type", "web") == "cli" else "",
                "goss_run_args": tests.get("args", ""),
                "tests_enabled": bool(tests.get("enabled", False)),
            })
    return images, builds


def main():
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    apps_arg = sys.argv[1].strip()
    force = "--force" in sys.argv[2:]

    if apps_arg in ("", "all"):
        apps = sorted(d for d in os.listdir(APPS_DIR) if os.path.isdir(os.path.join(APPS_DIR, d)))
    else:
        apps = [a.strip() for a in apps_arg.split(",") if a.strip()]

    result = {"images": [], "builds": []}
    for app in apps:
        if not os.path.isdir(os.path.join(APPS_DIR, app)):
            # e.g. an app deleted in this change
            log(f"{app}: not found, skipping")
            continue
        images, builds = build_app(app, force)
        result["images"].extend(images)
        result["builds"].extend(builds)

    print(json.dumps(result))


if __name__ == "__main__":
    main()

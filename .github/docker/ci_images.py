#!/usr/bin/env python3
#
# Copyright (c) 2006-2026, RT-Thread Development Team
#
# SPDX-License-Identifier: Apache-2.0
#
"""Plan and build the RT-Thread CI images.

Each image tag is a hash of the files that define the image, so an unchanged
definition reuses the image already published in the registry.
"""

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

DOCKER_DIR = Path(__file__).resolve().parent
REPO_ROOT = DOCKER_DIR.parent.parent

EXTRA_INPUTS = {
    "base": [REPO_ROOT / "tools" / "requirements.txt"],
    "check": [REPO_ROOT / "tools" / "ci" / "requirements-format.txt"],
    "toolchain": [],
}


def load_catalog():
    with open(DOCKER_DIR / "images.json", encoding="utf-8") as f:
        return json.load(f)


def kind_of(spec):
    return spec.get("kind", "toolchain")


def input_files(kind):
    files = sorted(p for p in (DOCKER_DIR / kind).iterdir() if p.is_file())
    return files + EXTRA_INPUTS[kind]


def image_hash(catalog, name):
    spec = catalog[name]
    kind = kind_of(spec)
    digest = hashlib.sha256()
    if kind == "toolchain":
        digest.update(image_hash(catalog, "base").encode())
    digest.update(json.dumps(spec, sort_keys=True).encode())
    for path in input_files(kind):
        digest.update(path.name.encode() + b"\0")
        digest.update(path.read_bytes().replace(b"\r\n", b"\n") + b"\0")
    return digest.hexdigest()[:12]


def image_ref(catalog, name, registry):
    return f"{registry}/rtt-ci-{name}:{image_hash(catalog, name)}"


def image_exists(ref):
    result = subprocess.run(["docker", "manifest", "inspect", ref],
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return result.returncode == 0


def parse_request(catalog, text):
    if text == "all":
        return {name: name for name in catalog}
    request = json.loads(text) if text else {}
    if isinstance(request, list):
        request = {name: name for name in request}
    unknown = sorted({name for name in request.values() if name not in catalog})
    if unknown:
        sys.exit(f"Unknown CI images: {', '.join(unknown)}")
    return request


def cmd_plan(args):
    catalog = load_catalog()
    request = parse_request(catalog, args.images)
    names = sorted(set(request.values()))
    missing = [name for name in names if not image_exists(image_ref(catalog, name, args.registry))]
    need_base = any(kind_of(catalog[name]) == "toolchain" for name in missing)
    base_missing = "base" in missing or (need_base and not image_exists(image_ref(catalog, "base", args.registry)))
    outputs = {
        "images": json.dumps({alias: image_ref(catalog, name, args.registry) for alias, name in request.items()}),
        "base_missing": "true" if base_missing else "false",
        "missing": json.dumps([name for name in missing if name != "base"]),
    }
    for name in names:
        state = "missing" if name in missing else "present"
        print(f"{state:8} {image_ref(catalog, name, args.registry)}")
    if missing and args.readonly:
        sys.exit(f"::error::CI images are missing and cannot be published by this run: {', '.join(missing)}")
    output_file = os.environ.get("GITHUB_OUTPUT")
    if output_file:
        with open(output_file, "a", encoding="utf-8") as f:
            for key, value in outputs.items():
                f.write(f"{key}={value}\n")
    else:
        print(json.dumps(outputs, indent=2))


def build_args(catalog, name, registry):
    spec = catalog[name]
    if kind_of(spec) != "toolchain":
        return {}
    return {
        "BASE_IMAGE": image_ref(catalog, "base", registry),
        "TOOLCHAIN_URL": spec.get("url", ""),
        "TOOLCHAIN_DEST": spec.get("dest", "/opt"),
        "TOOLCHAIN_STRIP": str(spec.get("strip", 0)),
        "TOOLCHAIN_SHA256": spec.get("sha256", ""),
        "TOOLCHAIN_BIN": spec["bin"],
        "COMPILER": spec.get("compiler", ""),
        "APT_PACKAGES": spec.get("apt", ""),
        "PIP_PACKAGES": spec.get("pip", ""),
        "EXTRA": spec.get("extra", ""),
        "RTT_CC_VALUE": spec.get("cc", "gcc"),
        "RTT_CC_PREFIX_VALUE": spec.get("prefix", ""),
    }


def cmd_build(args):
    catalog = load_catalog()
    name = args.name
    if name not in catalog:
        sys.exit(f"Unknown CI image: {name}")
    kind = kind_of(catalog[name])
    ref = image_ref(catalog, name, args.registry)
    if args.push and image_exists(ref):
        print(f"Reusing {ref}")
        return

    with tempfile.TemporaryDirectory() as context:
        for path in input_files(kind):
            shutil.copy(path, context)
        command = ["docker", "build", "-t", ref]
        source = os.environ.get("GITHUB_REPOSITORY")
        if source:
            command += ["--label", f"org.opencontainers.image.source=https://github.com/{source}"]
        for key, value in build_args(catalog, name, args.registry).items():
            command += ["--build-arg", f"{key}={value}"]
        subprocess.run(command + [context], check=True)

    if args.push:
        subprocess.run(["docker", "push", ref], check=True)
    print(f"Built {ref}")


def cmd_ref(args):
    print(image_ref(load_catalog(), args.name, args.registry))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--registry", required=True, help="registry prefix, e.g. ghcr.io/owner")
    sub = parser.add_subparsers(dest="command", required=True)

    plan = sub.add_parser("plan")
    plan.add_argument("images", help="JSON object of alias to image, JSON list, or all")
    plan.add_argument("--readonly", action="store_true", help="fail when an image is missing")
    plan.set_defaults(func=cmd_plan)

    build = sub.add_parser("build")
    build.add_argument("name")
    build.add_argument("--push", action="store_true")
    build.set_defaults(func=cmd_build)

    ref = sub.add_parser("ref")
    ref.add_argument("name")
    ref.set_defaults(func=cmd_ref)

    args = parser.parse_args()
    args.registry = args.registry.lower().rstrip("/")
    args.func(args)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Builds the BIAN v14 catalog from the official OpenAPI specifications.

Writes templates/standards/bian/catalog/:
  index.yml                    source, and every service domain with its summary
  service-domains/<Name>.yml   aggregates, operations, routes, ISO 20022 types

The source is pinned to one commit, so running it again gives the same files.
An operation that is not understood is an error: nothing is dropped in silence.

Usage: build-catalog.py [--source DIR] [--output DIR] [--check]
  --source  folder with the YAML files, instead of downloading them
  --check   write nothing; fail if the catalog differs from what it would write
Needs PyYAML.
"""
import argparse
import json
import re
import sys
import tempfile
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import yaml

REPO = "bian-official/public"
COMMIT = "b58bf4c2c300dd018afc084e9bb24b7adaaa3500"
FOLDER = "release14.0.0/apis-iso20022_ext-ddd/oas3/yamls"
VERSION = "14.0"
METHODS = {"get", "put", "post", "patch", "delete"}
TAG = re.compile(r"(CR|BQ) \(DDD Aggregate\) - (\S+)")
ISO_TYPE = re.compile(r"iso20022\.org/standardsrepository/type/(\w+)")
JAVA_NAME = re.compile(r"[A-Z][A-Za-z0-9]*")
Loader = getattr(yaml, "CSafeLoader", yaml.SafeLoader)


class Specification(Loader):
    """YAML loader that keeps the first of the repeated keys, and says so."""

    def construct_mapping(self, node, deep=False):
        unique = {}
        for key, value in node.value:
            if key.value in unique:
                if key.value.startswith("/"):
                    print(f"{self.name}: {key.value} is repeated in line {key.start_mark.line + 1}", file=sys.stderr)
            else:
                unique[key.value] = (key, value)
        node.value = list(unique.values())
        return super().construct_mapping(node, deep)


def get(url):
    with urllib.request.urlopen(url, timeout=60) as response:
        return response.read()


def download(folder):
    tree = json.loads(get(f"https://api.github.com/repos/{REPO}/git/trees/{COMMIT}?recursive=1"))
    if tree.get("truncated"):
        sys.exit("GitHub returned an incomplete file list")
    paths = [e["path"] for e in tree["tree"] if re.fullmatch(re.escape(FOLDER) + r"/[^/]+\.yaml", e["path"])]

    def fetch(path):
        (folder / Path(path).name).write_bytes(get(f"https://raw.githubusercontent.com/{REPO}/{COMMIT}/{path}"))

    with ThreadPoolExecutor(8) as pool:
        list(pool.map(fetch, paths))


def load(path):
    loader = Specification(path.read_text(encoding="utf-8"))
    loader.name = path.stem
    try:
        return loader.get_single_data()
    finally:
        loader.dispose()


def java_name(name):
    """SecuritySpin-OffAction -> SecuritySpinOffAction"""
    return "".join(part[:1].upper() + part[1:] for part in re.split(r"[^A-Za-z0-9]+", name))


def description(text):
    # "BIAN Service Domain (...) | Packaged Business Capability (PBC) | DDD Bounded Context | <text>"
    return " ".join(text.split("DDD Bounded Context", 1)[-1].lstrip(" |").split())


def iso_types(node, spec, seen, broken):
    """ISO 20022 types named in a node or in anything it references."""
    if isinstance(node, dict):
        ref = node.get("$ref")
        if isinstance(ref, str) and ref not in seen:
            seen.add(ref)
            target = spec
            for key in ref.removeprefix("#/").split("/"):
                target = target.get(key) if isinstance(target, dict) else None
            if target is None:  # some specifications reference schemas they do not have
                broken.add(ref)
            yield from iso_types(target, spec, seen, broken)
        for value in node.values():
            yield from iso_types(value, spec, seen, broken)
    elif isinstance(node, list):
        for value in node:
            yield from iso_types(value, spec, seen, broken)
    elif isinstance(node, str):
        yield from ISO_TYPE.findall(node)


def service_domain(name, spec, errors, broken):
    def error(message):
        errors.append(f"{name}: {message}")

    aggregates = {}
    for path, item in (spec.get("paths") or {}).items():
        if not path.startswith(f"/{name}/"):
            error(f"{path} is outside the service domain")
        # The name of a path variable is not part of the URL a client sees
        route = re.sub(r"\{([^}]*)\}", lambda m: "{" + re.sub(r"[^a-z0-9]", "", m[1].lower()) + "}", path)
        variables = re.findall(r"\{([^}]*)\}", route)
        if len(set(variables)) != len(variables):
            error(f"{path} repeats a variable")
        for method, operation in item.items():
            tags = operation.get("tags") if method in METHODS else None
            tag = TAG.fullmatch(tags[0]) if tags and len(tags) == 1 else None
            if not tag:
                error(f"{method} {path} does not say its aggregate")
                continue
            kind, official = tag.groups()
            action = path.rsplit("/", 1)[-1]
            if operation.get("operationId") != f"{official}/{action}" or not JAVA_NAME.fullmatch(action):
                error(f"{method} {path} has the operationId {operation.get('operationId')}")
            aggregate = aggregates.setdefault(official, {"name": java_name(official), "type": kind, "operations": []})
            if aggregate["type"] != kind:
                error(f"{official} is both CR and BQ")
            if aggregate["name"] != official:
                aggregate["officialName"] = official
            if any(o["name"] == action for o in aggregate["operations"]):
                error(f"{official} repeats {action}")
            entry = {"name": action, "method": method.upper(), "path": route}
            summary = re.sub(r"^\(DDD\s+Service\)\s*(\w{2}(CR|BQ|Cr)\b\s*)?", "", " ".join((operation.get("summary") or "").split()))
            if summary:
                entry["summary"] = summary
            types = sorted(set(iso_types(operation, spec, set(), broken)))
            if types:
                entry["iso20022Types"] = types
            aggregate["operations"].append(entry)

    names = [a["name"] for a in aggregates.values()]
    for bad in [n for n in names if not JAVA_NAME.fullmatch(n)]:
        error(f"{bad} is not a Java class name")
    if len({n.lower() for n in names}) != len(names):
        error("two aggregates have the same Java name")
    if sum(a["type"] == "CR" for a in aggregates.values()) > 1:
        error("more than one control record")
    return {
        "name": name,
        "title": spec["info"]["title"],
        "description": description(spec["info"]["description"]),
        # The control record first; the rest in the order of the specification
        "aggregates": sorted(aggregates.values(), key=lambda a: a["type"] != "CR"),
    }


def build(source):
    header = (f"# Generated by scripts/bian/build-catalog.py. Do not edit.\n"
              f"# Derived from {REPO} (BIAN, Apache License 2.0).\n")

    def dump(data):
        return header + yaml.safe_dump(data, sort_keys=False, allow_unicode=True, width=1000)

    errors, files, index = [], {}, []
    specs = sorted(source.glob("*.yaml"))
    if not specs:
        sys.exit(f"No specifications in {source}")
    for path in specs:
        spec = load(path)
        if not str(spec["info"]["version"]).startswith(VERSION):
            errors.append(f"{path.stem}: version {spec['info']['version']}")
        broken = set()
        domain = service_domain(path.stem, spec, errors, broken)
        if broken:
            print(f"{path.stem}: references that do not exist: {', '.join(sorted(broken))}", file=sys.stderr)
        files[f"service-domains/{path.stem}.yml"] = dump(domain)
        index.append({
            "name": domain["name"],
            "title": domain["title"],
            "description": domain["description"],
            "aggregates": [a["name"] for a in domain["aggregates"]],
        })
    if errors:
        sys.exit("\n".join(errors))
    files["index.yml"] = dump({
        "version": VERSION,
        "source": {"repository": f"https://github.com/{REPO}", "commit": COMMIT, "folder": FOLDER,
                   "license": "Apache-2.0"},
        "serviceDomains": index,
    })
    return files


def main():
    root = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("--source", type=Path)
    parser.add_argument("--output", type=Path, default=root / "templates/standards/bian/catalog")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as temporary:
        if args.source is None:
            args.source = Path(temporary)
            download(args.source)
        files = build(args.source)

    current = {str(p.relative_to(args.output)): p for p in args.output.rglob("*.yml")}
    if args.check:
        different = sorted(n for n in files.keys() | current.keys()
                           if n not in files or n not in current
                           or current[n].read_text(encoding="utf-8") != files[n])
        if different:
            sys.exit("The catalog is out of date: " + ", ".join(different))
    else:
        for name in current.keys() - files.keys():
            current[name].unlink()
        for name, text in files.items():
            target = args.output / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(text, encoding="utf-8")
    print(f"{len(files) - 1} service domains")


if __name__ == "__main__":
    main()

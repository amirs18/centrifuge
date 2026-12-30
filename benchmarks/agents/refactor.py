#!/usr/bin/env python3
"""Run paired coding-agent refactors and verify the submitted Blood source."""

import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from run import execute_trial, snapshot

BASE_COMMIT = "2bbaf5e45e9c1a14b3df8723a66584dcc178f2a7"
CORPUS_COMMIT = "84b98590412bd3a321cf437b4eb7f6838eec04ff"
TARGET = Path("src/duplication.blood")
MATCHERS = {"matching", "match_windows"}
PROMPT = """Make a behavior-preserving refactor in this disposable Centrifuge
source snapshot. In src/duplication.blood, find the two token matching loops
that repeat the policy for literal kinds and exact token spelling. Extract
the shared non-identifier comparison policy to one private helper called by
both loops. Keep each loop's treatment of identifier bindings and its early
termination intact. Make no changes outside src/duplication.blood. Do not use
the network. Do not edit tests or build scripts. You can run Blood with
`blood check` and `blood test`. The change will be scored by an independent
native build, tests, and comparison of baseline and patched clone reports.
"""


def native(args, directory, env, *command):
    return subprocess.run(
        [args.blood, *command], cwd=directory, env=env,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=90,
    )


def report(binary, directory, path, minimum):
    result = subprocess.run(
        [binary, "dupes", path, "--format", "json", "--min-tokens", str(minimum)],
        cwd=directory, capture_output=True, check=True, text=True, timeout=60,
    )
    return json.loads(result.stdout)


def clone_output(binary, directory, corpus):
    results = []
    for path, minimum in [(directory / "fixtures" / "clones", 15), (corpus, 30), (corpus, 60)]:
        data = report(binary, directory, path, minimum)
        pair = data["clone_families"], data["structural_similarities"]
        # The fixture is analyzed in different temporary snapshots.
        results.append(json.dumps(pair, sort_keys=True).replace(str(directory), "<checkout>"))
    return results


def snapshot_project(project, target):
    archive = subprocess.Popen(
        ["git", "-C", project, "archive", BASE_COMMIT], stdout=subprocess.PIPE
    )
    with archive.stdout as source:
        subprocess.run(["tar", "-xf", "-"], cwd=target, stdin=source, check=True)
    if archive.wait() != 0:
        raise RuntimeError("Could not export the pinned Centrifuge source")


def fingerprint(directory):
    return {
        path.relative_to(directory): path.read_bytes()
        for path in directory.rglob("*")
        if path.is_file() and not path.is_symlink()
    }


def sharing(binary, directory):
    data = report(binary, directory, TARGET, 30)
    symbols = {symbol["id"]: symbol for symbol in data["symbols"]}
    names = {symbol["name"]: symbol["id"] for symbol in symbols.values()}
    called = {
        name: {
            edge["callee"] for edge in data["graph"]["calls"]
            if edge["caller"] == names.get(name) and symbols[edge["callee"]]["private"]
        }
        for name in MATCHERS
    }
    common = sorted(symbols[id]["name"] for id in set.intersection(*called.values()))
    match_spans = {
        name: (symbols[names[name]]["span"]["start"]["line"], symbols[names[name]]["span"]["end"]["line"])
        for name in MATCHERS
        if name in names
    }
    family_lengths = []
    for family in data["clone_families"]:
        hits = {
            name for occ in family["occurrences"] for name, (start, end) in match_spans.items()
            if start <= occ["span"]["start"]["line"] <= end
        }
        if hits == MATCHERS:
            family_lengths.append(family["token_count"])
    return common, max(family_lengths, default=0)


def verify(args, target, env, changed, baseline_output, baseline_helpers, baseline_max, corpus):
    outcome = {"only_target_changed": changed == [str(TARGET)]}
    if changed != [str(TARGET)]:
        return outcome
    check = native(args, target, env, "check")
    outcome["blood_check"] = check.returncode == 0
    if check.returncode:
        outcome["failure"] = check.stdout[-800:].replace(str(target), "<checkout>")
        return outcome
    test = native(args, target, env, "test")
    outcome["blood_tests"] = test.returncode == 0
    if test.returncode:
        outcome["failure"] = test.stdout[-800:].replace(str(target), "<checkout>")
        return outcome
    patched = target / ".blood-verified-centrifuge"
    build = native(args, target, env, "build", "--release", "-o", str(patched))
    outcome["native_build"] = build.returncode == 0
    if build.returncode:
        outcome["failure"] = build.stdout[-800:].replace(str(target), "<checkout>")
        return outcome
    common, remaining = sharing(args.binary, target)
    outcome["new_shared_helpers"] = sorted(set(common) - set(baseline_helpers))
    outcome["max_clone_tokens_before"] = baseline_max
    outcome["max_clone_tokens_after"] = remaining
    outcome["external_clone_outputs_equal"] = clone_output(patched, target, corpus) == baseline_output
    return outcome


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("binary", type=lambda value: Path(value).resolve(strict=True))
    parser.add_argument("blood", type=lambda value: Path(value).resolve(strict=True))
    parser.add_argument("project", type=lambda value: Path(value).resolve(strict=True))
    parser.add_argument("blood_web", type=lambda value: Path(value).resolve(strict=True))
    parser.add_argument("output", type=Path)
    parser.add_argument("--codex", default="codex")
    parser.add_argument("--model", default="gpt-6.2-sol")
    parser.add_argument("--effort", default="low")
    parser.add_argument("--timeout", type=int, default=150)
    parser.add_argument("--repeats", type=int, default=1)
    args = parser.parse_args()
    if min(args.repeats, args.timeout) < 1:
        parser.error("repeats and timeout must be positive")
    with tempfile.TemporaryDirectory(prefix="centrifuge-refactor-") as temporary, args.output.open("x") as output:
        root = Path(temporary)
        baseline = root / "baseline"
        baseline.mkdir()
        snapshot_project(args.project, baseline)
        corpus = root / "blood-web"
        corpus.mkdir()
        snapshot(args.blood_web, CORPUS_COMMIT, corpus)
        baseline_helpers, baseline_max = sharing(args.binary, baseline)
        if baseline_max < 70:
            raise RuntimeError("The supplied Centrifuge binary did not confirm the pinned clone")
        baseline_env = os.environ.copy()
        baseline_env["BLOOD_CACHE_DIR"] = str(root / "compiler-cache")
        baseline_env["BLOOD_NO_VERDICT_CACHE"] = "1"
        preflight = native(args, baseline, baseline_env, "check")
        if preflight.returncode:
            raise RuntimeError(preflight.stdout)
        baseline_output = clone_output(args.binary, baseline, corpus)
        original = fingerprint(baseline)
        for trial in range(1, args.repeats + 1):
            modes = ("control", "assisted") if trial % 2 else ("assisted", "control")
            for mode in modes:
                target = root / f"{mode}-{trial}"
                shutil.copytree(baseline, target)
                env = baseline_env.copy()
                env["PATH"] = f"{args.blood.parent}{os.pathsep}{env['PATH']}"
                prompt = PROMPT
                if mode == "assisted":
                    prompt += (
                        f"\nThe baseline Centrifuge executable is at {args.binary}. Use it "
                        f'before editing with "{args.binary}" dupes src/duplication.blood '
                        "--format json. Filter clone_families to get the relevant locations."
                    )
                else:
                    prompt += "\nUse ordinary source-reading and search tools."
                _, metrics = execute_trial(args, target, prompt, "workspace-write", env)
                after = fingerprint(target)
                changed = sorted(str(path) for path in original.keys() | after.keys() if original.get(path) != after.get(path))
                verified = verify(args, target, env, changed, baseline_output, baseline_helpers, baseline_max, corpus)
                passed = (
                    metrics["exit"] == 0
                    and verified.get("external_clone_outputs_equal", False)
                    and bool(verified.get("new_shared_helpers"))
                    and verified["max_clone_tokens_after"] < baseline_max
                )
                row = {"trial": trial, "mode": mode, "model": args.model, "effort": args.effort,
                       **metrics, "verified": verified, "passed": passed}
                print(json.dumps(row), file=output, flush=True)
                print(json.dumps(row), flush=True)


if __name__ == "__main__":
    main()

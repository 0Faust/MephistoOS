#!/usr/bin/env python3
"""Check QML singletons for circular property-initialization dependencies.

Usage: python3 shell/tests/qml-singleton-cycles.py [shell_dir]
Exits 0 when no init-time cycles are found, 1 otherwise.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

COMMENT_OR_STR_RE = re.compile(
    r"//[^\n]*|/\*[\s\S]*?\*/|\"(?:\\.|[^\"\\])*\"|'(?:\\.|[^'\\])*'"
)
PRAGMA_SINGLETON_RE = re.compile(r"(?m)^\s*pragma\s+Singleton\b")
PROPERTY_LINE_RE = re.compile(r"(?m)^\s*(?:readonly\s+|default\s+|required\s+)?property\b[^:\n]*:\s*(.+)$")


def strip_noise(text: str) -> str:
    return COMMENT_OR_STR_RE.sub(lambda m: "\n" * m.group(0).count("\n") + " ", text)


def find_singletons(root: Path) -> dict[str, Path]:
    singletons: dict[str, Path] = {}
    for path in sorted(root.rglob("*.qml")):
        try:
            head = path.read_text(encoding="utf-8", errors="ignore")[:512]
        except OSError:
            continue
        if PRAGMA_SINGLETON_RE.search(head):
            singletons[path.stem] = path
    return singletons


def build_init_graph(singletons: dict[str, Path]) -> dict[str, set[str]]:
    names = sorted(singletons.keys(), key=len, reverse=True)
    if not names:
        return {}
    ref_re = re.compile(r"\b(" + "|".join(re.escape(n) for n in names) + r")\s*\.")
    graph: dict[str, set[str]] = {n: set() for n in singletons}

    for name, path in singletons.items():
        text = strip_noise(path.read_text(encoding="utf-8", errors="ignore"))
        for match in PROPERTY_LINE_RE.finditer(text):
            rhs = match.group(1)
            for ref in ref_re.findall(rhs):
                if ref != name:
                    graph[name].add(ref)
    return graph


def find_cycles(graph: dict[str, set[str]]) -> list[list[str]]:
    cycles: list[list[str]] = []
    seen: set[tuple[str, ...]] = set()
    state: dict[str, int] = {}  # 0=unvisited, 1=visiting, 2=done
    stack: list[str] = []

    def dfs(node: str) -> None:
        state[node] = 1
        stack.append(node)
        for nxt in sorted(graph.get(node, ())):
            st = state.get(nxt, 0)
            if st == 1:
                idx = stack.index(nxt)
                cyc = stack[idx:]
                # canonical rotation to deduplicate
                min_i = min(range(len(cyc)), key=lambda i: cyc[i])
                canon = tuple(cyc[min_i:] + cyc[:min_i])
                if canon not in seen:
                    seen.add(canon)
                    cycles.append(list(canon) + [canon[0]])
            elif st == 0:
                dfs(nxt)
        stack.pop()
        state[node] = 2

    for node in sorted(graph):
        if state.get(node, 0) == 0:
            dfs(node)
    return cycles


def main() -> int:
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent
    singletons = find_singletons(root)
    graph = build_init_graph(singletons)
    cycles = find_cycles(graph)
    if cycles:
        for cyc in cycles:
            print("cycle: " + " -> ".join(cyc))
        print(f"{len(cycles)} singleton cycle(s) across {len(singletons)} singletons")
        return 1
    print(f"0 singleton cycles across {len(singletons)} singletons")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

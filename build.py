#!/usr/bin/env python3
"""
Newsoyes Hub v3.0 Bundler & Cloud Manifest Generator (build.py)
Bundles core/*.luau + games/*.luau + loader.luau into dist/NewsoyesHub.luau
and generates manifest.json for GitHub Cloud Auto-Updater.
"""

from datetime import datetime
import json
import os
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parent
DIST_DIR = ROOT / "dist"
OUT_FILE = DIST_DIR / "NewsoyesHub.luau"
MANIFEST_FILE = ROOT / "manifest.json"
VERSION = "3.11.0"

CORE_ORDER = [
    "core/maid",
    "core/i18n",
    "core/config",
    "core/registry",
    "core/themes",
    "core/hud_overlay",
    "core/webhook",
    "core/companion",
    "core/universal_features",
    "core/launcher",
]

EXPORT_TYPE_RE = re.compile(r"^(\s*)export\s+type\s+", re.MULTILINE)


def read_module(path: Path) -> str:
    text = path.read_text(encoding="utf-8")
    return EXPORT_TYPE_RE.sub(r"\1type ", text)


def parse_registry_for_manifest() -> list[dict]:
    reg_text = (ROOT / "core" / "registry.luau").read_text(encoding="utf-8")
    entries: list[dict] = []
    blocks = re.findall(r'\{\s*id\s*=\s*"([^"]+)"(.*?)\},', reg_text, re.DOTALL)
    for game_id, body in blocks:
        name_m = re.search(r'name\s*=\s*"([^"]+)"', body)
        cat_m = re.search(r'category\s*=\s*"([^"]+)"', body)
        ver_m = re.search(r'version\s*=\s*"([^"]+)"', body)
        uni_m = re.search(r'universeId\s*=\s*(\d+)', body)
        entries.append(
            {
                "id": game_id,
                "name": name_m.group(1) if name_m else game_id,
                "category": cat_m.group(1) if cat_m else "General",
                "version": ver_m.group(1) if ver_m else VERSION,
                "universeId": int(uni_m.group(1)) if uni_m else None,
                "module": f"games/{game_id}.luau",
            }
        )
    return entries


def main() -> None:
    DIST_DIR.mkdir(parents=True, exist_ok=True)
    now_str = datetime.now().strftime("%Y-%m-%d %H:%M:%S")

    parts: list[str] = [
        "-- ============================================================",
        f"--  Newsoyes Hub v{VERSION} (Bundled Single-File Release)",
        "--  Team: Newsoyes",
        f"--  Built: {now_str}",
        "--  DO NOT EDIT DIRECTLY -- edit core/ or games/ and run: python build.py",
        "-- ============================================================",
        "",
        "local __NEWSOYES_MODULES = {}",
        "rawset(getfenv(), '__NEWSOYES_MODULES', __NEWSOYES_MODULES)",
        "",
    ]

    for mod_key in CORE_ORDER:
        mod_path = ROOT / f"{mod_key}.luau"
        if not mod_path.is_file():
            raise FileNotFoundError(f"Missing core module: {mod_path}")
        parts.append(f"-- >>> MODULE: {mod_key}")
        parts.append(f"__NEWSOYES_MODULES['{mod_key}'] = function()")
        parts.append(read_module(mod_path))
        parts.append("end")
        parts.append("")

    games_dir = ROOT / "games"
    game_files = sorted(games_dir.glob("*.luau"), key=lambda p: p.name.lower())
    for gf in game_files:
        mod_key = f"games/{gf.stem}"
        parts.append(f"-- >>> MODULE: {mod_key}")
        parts.append(f"__NEWSOYES_MODULES['{mod_key}'] = function()")
        parts.append(read_module(gf))
        parts.append("end")
        parts.append("")

    loader_text = (ROOT / "loader.luau").read_text(encoding="utf-8")
    parts.append("-- >>> ENTRY: loader.luau")
    parts.append(loader_text)
    parts.append("")

    bundle = "\n".join(parts)
    OUT_FILE.write_text(bundle, encoding="utf-8", newline="\n")

    # Generate manifest.json for GitHub Cloud Auto-Updater
    manifest = {
        "name": "Newsoyes Hub",
        "team": "Team Newsoyes",
        "version": VERSION,
        "builtAt": now_str,
        "bundle": "dist/NewsoyesHub.luau",
        "coreModules": [f"{m}.luau" for m in CORE_ORDER],
        "games": parse_registry_for_manifest(),
    }
    MANIFEST_FILE.write_text(
        json.dumps(manifest, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
        newline="\n",
    )

    # Mirror bundle into Real's workspace for seamless queue_on_teleport (HQ <-> Missions)
    local_app = os.environ.get("LOCALAPPDATA")
    if local_app:
        real_ws = Path(local_app) / "Real" / "workspace"
        if real_ws.is_dir():
            autoload_dir = real_ws / "NewsoyesHub"
            autoload_dir.mkdir(parents=True, exist_ok=True)
            (autoload_dir / "autoload_bundle.luau").write_text(bundle, encoding="utf-8", newline="\n")
        real_mcp_scripts = Path(local_app) / "Real" / "scripts" / "MCP"
        if real_mcp_scripts.is_dir():
            (real_mcp_scripts / "NewsoyesHub.luau").write_text(bundle, encoding="utf-8", newline="\n")

    size_kb = OUT_FILE.stat().st_size / 1024
    line_count = bundle.count("\n") + 1
    if re.search(r"^\s*export\s+type\s+", bundle, re.MULTILINE):
        raise RuntimeError("Stray 'export type' found in bundled output!")
    # Guard against direct workspace.ZY_* indexing in code (skipping comments and [[...]] changelog strings)
    in_long_str = False
    for ln_no, ln in enumerate(bundle.splitlines(), 1):
        stripped = ln.lstrip()
        if "]]" in ln and in_long_str:
            in_long_str = False
            continue
        if "[[" in ln and "]]" not in ln:
            in_long_str = True
            continue
        if in_long_str or stripped.startswith("--"):
            continue
        if re.search(r"\bworkspace\.ZY_[A-Za-z0-9_]+", stripped):
            raise RuntimeError(f"Direct workspace.ZY_* access at line {ln_no}: {stripped}")
    print(
        f"Built {OUT_FILE} ({size_kb:.1f} KB, {line_count} lines) + {MANIFEST_FILE.name} [v{VERSION}] with "
        f"{len(CORE_ORDER)} core modules and {len(game_files)} game modules."
    )


if __name__ == "__main__":
    main()

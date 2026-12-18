"""Render the git-ignored export_presets.cfg from the versioned Android template.

AGENTS.md forbids committing export_presets.cfg because the editor writes
signing secrets into it. CI (and developers) therefore generate it from
ci/export_presets/android.template.cfg; signing keys are supplied separately
through Godot's GODOT_ANDROID_KEYSTORE_* environment variables.
"""

from __future__ import annotations

import argparse
import re
from pathlib import Path

DEFAULT_TEMPLATE = (
    Path(__file__).resolve().parent / "export_presets" / "android.template.cfg"
)
DEFAULT_PACKAGE_NAME = "com.tacticalvs.game"
TOKEN_RE = re.compile(r"\{\{([A-Z_]+)\}\}")
VERSION_NAME_RE = re.compile(r"^[0-9A-Za-z][0-9A-Za-z._+-]*$")
PACKAGE_NAME_RE = re.compile(r"^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$")


def render_export_preset(
    template_text: str,
    *,
    version_name: str,
    version_code: int,
    package_name: str = DEFAULT_PACKAGE_NAME,
) -> str:
    """Substitute validated build values into the Android export template."""
    if version_code < 1:
        raise ValueError("version_code must be >= 1")
    if not VERSION_NAME_RE.match(version_name):
        raise ValueError(f"invalid version_name: {version_name!r}")
    if not PACKAGE_NAME_RE.match(package_name):
        raise ValueError(f"invalid Android package name: {package_name!r}")

    tokens = set(TOKEN_RE.findall(template_text))
    replacements = {
        "VERSION_CODE": str(version_code),
        "VERSION_NAME": version_name,
        "PACKAGE_NAME": package_name,
    }
    unknown = tokens - set(replacements)
    if unknown:
        raise ValueError(f"unknown template tokens: {', '.join(sorted(unknown))}")
    missing = set(replacements) - tokens
    if missing:
        raise ValueError(f"template is missing tokens: {', '.join(sorted(missing))}")

    rendered = template_text
    for token, value in replacements.items():
        rendered = rendered.replace("{{" + token + "}}", value)
    if "{{" in rendered or "}}" in rendered:
        raise ValueError("unresolved template markers remain after rendering")
    if not rendered.endswith("\n"):
        rendered += "\n"
    return rendered


def generate_export_preset(
    template_path: Path,
    output_path: Path,
    *,
    version_name: str,
    version_code: int,
    package_name: str = DEFAULT_PACKAGE_NAME,
) -> None:
    """Read the template, validate substitutions and write the preset file."""
    rendered = render_export_preset(
        template_path.read_text(encoding="utf-8"),
        version_name=version_name,
        version_code=version_code,
        package_name=package_name,
    )
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(rendered, encoding="utf-8", newline="\n")


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--template", type=Path, default=DEFAULT_TEMPLATE)
    parser.add_argument("--output", type=Path, default=Path("export_presets.cfg"))
    parser.add_argument("--version-name", required=True)
    parser.add_argument("--version-code", required=True, type=int)
    parser.add_argument("--package-name", default=DEFAULT_PACKAGE_NAME)
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    error_parser = argparse.ArgumentParser(add_help=False)
    try:
        generate_export_preset(
            args.template,
            args.output,
            version_name=args.version_name,
            version_code=args.version_code,
            package_name=args.package_name,
        )
    except (OSError, ValueError) as error:
        error_parser.exit(1, f"error: {error}\n")

    print(
        "Wrote %s for TACTICAL VS %s (versionCode %d, package %s)"
        % (args.output, args.version_name, args.version_code, args.package_name)
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

"""Configure Godot EditorSettings for headless Android exports on Linux CI.

Godot keeps the Android SDK path, JDK path and debug keystore in a versioned
EditorSettings resource: <config>/godot/editor_settings-<major>.<minor>.tres.
Writing those four settings before a headless export is deterministic and
preserves every unrelated setting already present in the file.

The release keystore is intentionally not stored here: release builds receive
it through GODOT_ANDROID_KEYSTORE_RELEASE_* environment variables.
"""

from __future__ import annotations

import argparse
import os
import re
import subprocess
from dataclasses import dataclass
from pathlib import Path

GODOT_VERSION_RE = re.compile(r"^(\d+)\.(\d+)")
DEFAULT_DEBUG_KEYSTORE_USER = "androiddebugkey"
DEFAULT_DEBUG_KEYSTORE_PASSWORD = "android"


@dataclass(frozen=True)
class AndroidToolchain:
    """Absolute paths and credentials required for debug Android exports."""

    android_sdk: Path
    java_sdk: Path
    debug_keystore: Path
    debug_keystore_user: str = DEFAULT_DEBUG_KEYSTORE_USER
    debug_keystore_password: str = DEFAULT_DEBUG_KEYSTORE_PASSWORD


def parse_godot_minor(version_output: str) -> str:
    """Return 'major.minor' from `godot --version` output."""
    lines = version_output.strip().splitlines()
    first_line = lines[0].strip() if lines else ""
    match = GODOT_VERSION_RE.match(first_line)
    if match is None:
        raise ValueError(f"cannot parse Godot version from {version_output!r}")
    return f"{match.group(1)}.{match.group(2)}"


def default_config_home() -> Path:
    """Return the XDG config root Godot uses on Linux."""
    xdg_config_home = os.environ.get("XDG_CONFIG_HOME", "").strip()
    if xdg_config_home:
        return Path(xdg_config_home)
    return Path.home() / ".config"


def editor_settings_path(config_home: Path, godot_minor: str) -> Path:
    """Return the Godot 4.3+ EditorSettings file path for the given version."""
    return config_home / "godot" / f"editor_settings-{godot_minor}.tres"


def validate_toolchain(toolchain: AndroidToolchain) -> None:
    """Fail fast when required Android/JDK tools or the keystore are absent."""
    required_files = {
        "Android platform-tools (adb)": toolchain.android_sdk
        / "platform-tools"
        / "adb",
        "Java runtime": toolchain.java_sdk / "bin" / "java",
        "Java keytool": toolchain.java_sdk / "bin" / "keytool",
        "debug keystore": toolchain.debug_keystore,
    }
    missing = [
        f"{label}: {path}"
        for label, path in required_files.items()
        if not path.is_file()
    ]
    if not (toolchain.android_sdk / "build-tools").is_dir():
        missing.append(f"Android build-tools: {toolchain.android_sdk / 'build-tools'}")
    if missing:
        raise ValueError("invalid Android toolchain:\n  - " + "\n  - ".join(missing))


def _gd_string(value: str) -> str:
    escaped = value.replace("\\", "\\\\").replace('"', '\\"')
    escaped = escaped.replace("\n", "\\n").replace("\r", "\\r")
    return f'"{escaped}"'


def android_editor_values(toolchain: AndroidToolchain) -> dict[str, str]:
    """Return the EditorSettings keys and already-serialized GDScript values."""
    return {
        "export/android/android_sdk_path": _gd_string(str(toolchain.android_sdk)),
        "export/android/java_sdk_path": _gd_string(str(toolchain.java_sdk)),
        "export/android/debug_keystore": _gd_string(str(toolchain.debug_keystore)),
        "export/android/debug_keystore_user": _gd_string(toolchain.debug_keystore_user),
        "export/android/debug_keystore_pass": _gd_string(
            toolchain.debug_keystore_password
        ),
        "export/android/shutdown_adb_on_exit": "true",
    }


def merge_editor_settings(existing_text: str | None, values: dict[str, str]) -> str:
    """Merge settings into an EditorSettings resource, preserving other keys."""
    if not existing_text or not existing_text.strip():
        lines = [
            '[gd_resource type="EditorSettings" format=3]',
            "",
            "[resource]",
            "",
        ]
        lines.extend(f"{key} = {value}" for key, value in values.items())
        return "\n".join(lines) + "\n"

    lines = existing_text.splitlines()
    try:
        resource_index = next(
            index for index, line in enumerate(lines) if line.strip() == "[resource]"
        )
    except StopIteration as error:
        raise ValueError("existing EditorSettings has no [resource] section") from error

    section_end = len(lines)
    for index in range(resource_index + 1, len(lines)):
        if lines[index].lstrip().startswith("["):
            section_end = index
            break

    remaining = dict(values)
    for index in range(resource_index + 1, section_end):
        stripped = lines[index].strip()
        for key in list(remaining):
            if re.match(rf"^{re.escape(key)}\s*=", stripped):
                lines[index] = f"{key} = {remaining.pop(key)}"
                break

    insert_at = section_end
    for key, value in remaining.items():
        lines.insert(insert_at, f"{key} = {value}")
        insert_at += 1

    return "\n".join(lines).rstrip("\n") + "\n"


def write_editor_settings(path: Path, values: dict[str, str]) -> None:
    """Atomically create or update the EditorSettings resource."""
    existing = path.read_text(encoding="utf-8") if path.exists() else None
    rendered = merge_editor_settings(existing, values)
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary_path = path.with_name(path.name + ".tmp")
    temporary_path.write_text(rendered, encoding="utf-8", newline="\n")
    temporary_path.replace(path)


def detect_godot_minor() -> str:
    """Ask the Godot binary on PATH for its version."""
    result = subprocess.run(
        ["godot", "--version"],
        check=True,
        capture_output=True,
        text=True,
    )
    return parse_godot_minor(result.stdout)


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--android-sdk", required=True, type=Path)
    parser.add_argument("--java-sdk", required=True, type=Path)
    parser.add_argument("--debug-keystore", required=True, type=Path)
    parser.add_argument(
        "--debug-keystore-user",
        default=DEFAULT_DEBUG_KEYSTORE_USER,
    )
    parser.add_argument(
        "--debug-keystore-password",
        default=DEFAULT_DEBUG_KEYSTORE_PASSWORD,
    )
    parser.add_argument(
        "--godot-version",
        default="",
        help="Version string override instead of running `godot --version`.",
    )
    parser.add_argument(
        "--config-home",
        type=Path,
        default=None,
        help="Override the Godot config root (default: XDG_CONFIG_HOME or ~/.config).",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    error_parser = argparse.ArgumentParser(add_help=False)
    try:
        config_home = (
            args.config_home.expanduser().resolve()
            if args.config_home is not None
            else default_config_home().expanduser().resolve()
        )
        godot_minor = (
            parse_godot_minor(args.godot_version)
            if args.godot_version.strip()
            else detect_godot_minor()
        )
        toolchain = AndroidToolchain(
            android_sdk=args.android_sdk.expanduser().resolve(),
            java_sdk=args.java_sdk.expanduser().resolve(),
            debug_keystore=args.debug_keystore.expanduser().resolve(),
            debug_keystore_user=args.debug_keystore_user,
            debug_keystore_password=args.debug_keystore_password,
        )
        validate_toolchain(toolchain)
        settings_path = editor_settings_path(config_home, godot_minor)
        write_editor_settings(settings_path, android_editor_values(toolchain))
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        error_parser.exit(1, f"error: {error}\n")

    print(f"Configured Godot {godot_minor} Android export settings: {settings_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

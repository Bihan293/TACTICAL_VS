"""Resolve Android build metadata for CI.

Release tags must match vMAJOR.MINOR.PATCH. Their Android versionCode is
derived deterministically as major * 1_000_000 + minor * 1_000 + patch.

Every other build is a development build:
- versionName: <project version>-dev.<run number>
- versionCode: <run number>
- release tag: v<project major>.<project minor>.<run number>

The development release tag follows the convention used by FRONTLINE_Godot so
every push to main produces an installable GitHub Release.

Only the standard library is used so the script works before any pip install.
"""

from __future__ import annotations

import argparse
import os
import re
from dataclasses import dataclass
from pathlib import Path

APP_SLUG = "TACTICAL_VS"
APK_FILENAME = f"{APP_SLUG}.apk"
APK_PATH = f"build/{APK_FILENAME}"
RELEASE_TAG_RE = re.compile(r"^v(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$")
PROJECT_VERSION_RE = re.compile(r'^config/version\s*=\s*"([^"]+)"\s*$')
PROJECT_VERSION_PREFIX_RE = re.compile(r"^(0|[1-9]\d*)\.(0|[1-9]\d*)(?:\.|$)")
MAX_MAJOR = 1999
MAX_MINOR = 999
MAX_PATCH = 999


@dataclass(frozen=True)
class BuildInfo:
    """Immutable metadata shared by the build and release jobs."""

    channel: str
    is_release: bool
    version_name: str
    version_code: int
    apk_filename: str
    apk_path: str
    release_tag: str
    release_name: str
    prerelease: bool
    make_latest: bool

    def as_github_outputs(self) -> dict[str, str]:
        """Return scalar values safe for the GITHUB_OUTPUT key=value format."""
        return {
            "channel": self.channel,
            "is_release": "true" if self.is_release else "false",
            "version_name": self.version_name,
            "version_code": str(self.version_code),
            "apk_filename": self.apk_filename,
            "apk_path": self.apk_path,
            "release_tag": self.release_tag,
            "release_name": self.release_name,
            "prerelease": "true" if self.prerelease else "false",
            "make_latest": "true" if self.make_latest else "false",
        }


def read_project_version(project_file: Path) -> str:
    """Read application/config/version from a Godot project.godot file."""
    section = ""
    for raw_line in project_file.read_text(encoding="utf-8").splitlines():
        line = raw_line.strip()
        if not line or line.startswith(";"):
            continue
        if line.startswith("[") and line.endswith("]"):
            section = line[1:-1]
            continue
        if section != "application":
            continue
        match = PROJECT_VERSION_RE.match(line)
        if match:
            version = match.group(1).strip()
            if version:
                return version
    raise ValueError(f"application/config/version not found in {project_file}")


def release_version_code(major: int, minor: int, patch: int) -> int:
    """Convert a semantic release version to a stable Android versionCode."""
    if not (0 <= major <= MAX_MAJOR):
        raise ValueError(f"major version must be between 0 and {MAX_MAJOR}")
    if not (0 <= minor <= MAX_MINOR):
        raise ValueError(f"minor version must be between 0 and {MAX_MINOR}")
    if not (0 <= patch <= MAX_PATCH):
        raise ValueError(f"patch version must be between 0 and {MAX_PATCH}")

    code = major * 1_000_000 + minor * 1_000 + patch
    if code < 1:
        raise ValueError(
            "v0.0.0 is not a valid release version: versionCode must be >= 1"
        )
    return code


def dev_release_tag(project_version: str, run_number: int) -> str:
    """Return the FRONTLINE-style vMAJOR.MINOR.RUN release tag."""
    if run_number < 1:
        raise ValueError("run_number must be a positive integer")
    match = PROJECT_VERSION_PREFIX_RE.match(project_version)
    if match is None:
        raise ValueError(
            f"project version must start with MAJOR.MINOR, got {project_version!r}"
        )
    return f"v{match.group(1)}.{match.group(2)}.{run_number}"


def resolve_build_info(
    project_version: str,
    ref_type: str,
    ref_name: str,
    run_number: int,
) -> BuildInfo:
    """Resolve version, channel, release tag and artifact paths from CI context."""
    if run_number < 1:
        raise ValueError("run_number must be a positive integer")
    if not project_version or any(char.isspace() for char in project_version):
        raise ValueError(f"invalid project version: {project_version!r}")

    if ref_type == "tag":
        match = RELEASE_TAG_RE.match(ref_name)
        if match is None:
            raise ValueError(
                f"release tag must match vMAJOR.MINOR.PATCH, got {ref_name!r}"
            )
        major, minor, patch = (int(component) for component in match.groups())
        version_code = release_version_code(major, minor, patch)
        return BuildInfo(
            channel="release",
            is_release=True,
            version_name=ref_name[1:],
            version_code=version_code,
            apk_filename=APK_FILENAME,
            apk_path=APK_PATH,
            release_tag=ref_name,
            release_name=f"TACTICAL VS {ref_name}",
            prerelease=False,
            make_latest=True,
        )

    tag = dev_release_tag(project_version, run_number)
    return BuildInfo(
        channel="debug",
        is_release=False,
        version_name=f"{project_version}-dev.{run_number}",
        version_code=run_number,
        apk_filename=APK_FILENAME,
        apk_path=APK_PATH,
        release_tag=tag,
        release_name=f"TACTICAL VS {tag}",
        prerelease=False,
        make_latest=True,
    )


def _env_int(name: str, default: int) -> int:
    raw_value = os.environ.get(name, "").strip()
    if not raw_value:
        return default
    try:
        return int(raw_value)
    except ValueError as error:
        raise ValueError(f"{name} must be an integer, got {raw_value!r}") from error


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=Path("project.godot"))
    parser.add_argument("--ref-type", default=os.environ.get("GITHUB_REF_TYPE", ""))
    parser.add_argument("--ref-name", default=os.environ.get("GITHUB_REF_NAME", ""))
    parser.add_argument(
        "--run-number",
        type=int,
        default=None,
        help="Workflow run number (defaults to GITHUB_RUN_NUMBER).",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(add_help=False)
    args = parse_args(argv)
    try:
        run_number = (
            args.run_number
            if args.run_number is not None
            else _env_int("GITHUB_RUN_NUMBER", 0)
        )
        info = resolve_build_info(
            project_version=read_project_version(args.project),
            ref_type=args.ref_type,
            ref_name=args.ref_name,
            run_number=run_number,
        )
    except (OSError, ValueError) as error:
        parser.exit(1, f"error: {error}\n")

    for key, value in info.as_github_outputs().items():
        print(f"{key}={value}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

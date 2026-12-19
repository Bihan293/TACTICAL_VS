"""Render GitHub Release notes and validate metadata from the Android build.

The Android job resolves the tag, display name and flags in build_info.py.
This module validates those values, renders Markdown notes and exposes the
same metadata as GITHUB_OUTPUT values for softprops/action-gh-release.
Only the standard library is used.
"""

from __future__ import annotations

import argparse
import os
import re
from dataclasses import dataclass
from pathlib import Path

RELEASE_TAG_RE = re.compile(r"^v(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)$")


@dataclass(frozen=True)
class ReleaseMetadata:
    """Tag, display name, notes and flags for one GitHub Release."""

    tag: str
    name: str
    body: str
    prerelease: bool
    make_latest: bool

    def as_github_outputs(self) -> dict[str, str]:
        """Return scalar values safe for the GITHUB_OUTPUT key=value format."""
        return {
            "tag": self.tag,
            "name": self.name,
            "prerelease": "true" if self.prerelease else "false",
            "make_latest": "true" if self.make_latest else "false",
        }


def _require(name: str, value: str) -> str:
    cleaned = value.strip()
    if not cleaned:
        raise ValueError(f"{name} is required")
    return cleaned


def _parse_version_code(raw_value: str) -> int:
    raw_value = _require("VERSION_CODE", raw_value)
    try:
        version_code = int(raw_value)
    except ValueError as error:
        raise ValueError(
            f"VERSION_CODE must be an integer, got {raw_value!r}"
        ) from error
    if version_code < 1:
        raise ValueError("VERSION_CODE must be >= 1")
    return version_code


def _parse_bool(name: str, raw_value: str) -> bool:
    normalized = raw_value.strip().lower()
    if normalized == "true":
        return True
    if normalized == "false":
        return False
    raise ValueError(f"{name} must be 'true' or 'false', got {raw_value!r}")


def _release_body(
    *,
    tag: str,
    version_name: str,
    version_code: int,
    apk_filename: str,
    commit_sha: str,
    godot_version: str,
) -> str:
    return (
        "\n".join(
            [
                f"## TACTICAL VS {tag}",
                "",
                (
                    "Подписанный release APK для Android (arm64-v8a, Vulkan / Mobile "
                    "renderer, Jolt Physics)."
                ),
                "",
                "### Установка",
                (
                    f"Скачайте **{apk_filename}** из раздела Assets ниже "
                    "и установите на устройство Android."
                ),
                "",
                "### Сборка",
                f"- Версия: {version_name} (version code {version_code})",
                f"- Коммит: {commit_sha}",
                f"- Godot: {godot_version}",
                "- Подпись: release keystore из GitHub Secrets",
                "",
                "Подпись и целостность APK проверены в CI через apksigner verify.",
            ]
        )
        + "\n"
    )


def _dev_body(
    *,
    tag: str,
    version_name: str,
    version_code: int,
    apk_filename: str,
    commit_sha: str,
    run_url: str,
    run_number: str,
    godot_version: str,
) -> str:
    return (
        "\n".join(
            [
                f"## TACTICAL VS {tag}",
                "",
                (
                    "Автоматическая debug-сборка из ветки main. Не для публикации в "
                    "Google Play."
                ),
                "",
                "### Установка",
                (
                    f"Скачайте **{apk_filename}** из раздела Assets ниже "
                    "и установите на Android."
                ),
                "",
                (
                    "Debug-сборка подписана одноразовым debug-ключом CI. "
                    "Чтобы установить release-сборку поверх неё, сначала удалите "
                    "dev-версию с устройства."
                ),
                "",
                "### Сборка",
                f"- Версия: {version_name} (version code {version_code})",
                f"- Коммит: {commit_sha}",
                f"- Запуск: #{run_number} ({run_url})",
                f"- Godot: {godot_version}",
                f"- Тег: {tag}",
            ]
        )
        + "\n"
    )


def build_release_metadata(
    *,
    is_release: bool,
    release_tag: str,
    release_name: str,
    prerelease: bool,
    make_latest: bool,
    version_name: str,
    version_code: str,
    apk_filename: str,
    commit_sha: str,
    run_url: str,
    run_number: str,
    godot_version: str,
) -> ReleaseMetadata:
    """Validate build metadata and render notes for one GitHub Release."""
    release_tag = _require("RELEASE_TAG", release_tag)
    if RELEASE_TAG_RE.match(release_tag) is None:
        raise ValueError(
            f"release tag must match vMAJOR.MINOR.PATCH, got {release_tag!r}"
        )
    release_name = _require("RELEASE_NAME", release_name)
    apk_filename = _require("APK_FILENAME", apk_filename)
    version_name = _require("VERSION_NAME", version_name)
    parsed_version_code = _parse_version_code(version_code)
    commit_sha = _require("COMMIT_SHA", commit_sha)
    godot_version = _require("GODOT_VERSION", godot_version)

    if is_release:
        if release_tag != f"v{version_name}":
            raise ValueError(
                f"release tag {release_tag!r} does not match version {version_name!r}"
            )
        body = _release_body(
            tag=release_tag,
            version_name=version_name,
            version_code=parsed_version_code,
            apk_filename=apk_filename,
            commit_sha=commit_sha,
            godot_version=godot_version,
        )
    else:
        run_url = _require("RUN_URL", run_url)
        run_number = _require("RUN_NUMBER", run_number)
        body = _dev_body(
            tag=release_tag,
            version_name=version_name,
            version_code=parsed_version_code,
            apk_filename=apk_filename,
            commit_sha=commit_sha,
            run_url=run_url,
            run_number=run_number,
            godot_version=godot_version,
        )

    return ReleaseMetadata(
        tag=release_tag,
        name=release_name,
        body=body,
        prerelease=prerelease,
        make_latest=make_latest,
    )


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--is-release", default=os.environ.get("IS_RELEASE", ""))
    parser.add_argument("--release-tag", default=os.environ.get("RELEASE_TAG", ""))
    parser.add_argument("--release-name", default=os.environ.get("RELEASE_NAME", ""))
    parser.add_argument("--prerelease", default=os.environ.get("PRERELEASE", ""))
    parser.add_argument("--make-latest", default=os.environ.get("MAKE_LATEST", ""))
    parser.add_argument("--version-name", default=os.environ.get("VERSION_NAME", ""))
    parser.add_argument("--version-code", default=os.environ.get("VERSION_CODE", ""))
    parser.add_argument("--apk-filename", default=os.environ.get("APK_FILENAME", ""))
    parser.add_argument("--commit-sha", default=os.environ.get("COMMIT_SHA", ""))
    parser.add_argument("--run-url", default=os.environ.get("RUN_URL", ""))
    parser.add_argument("--run-number", default=os.environ.get("RUN_NUMBER", ""))
    parser.add_argument("--godot-version", default=os.environ.get("GODOT_VERSION", ""))
    parser.add_argument(
        "--body-output",
        type=Path,
        required=True,
        help="File to write the Markdown release body to.",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    error_parser = argparse.ArgumentParser(add_help=False)
    try:
        args = parse_args(argv)
        metadata = build_release_metadata(
            is_release=_parse_bool("IS_RELEASE", args.is_release),
            release_tag=args.release_tag,
            release_name=args.release_name,
            prerelease=_parse_bool("PRERELEASE", args.prerelease),
            make_latest=_parse_bool("MAKE_LATEST", args.make_latest),
            version_name=args.version_name,
            version_code=args.version_code,
            apk_filename=args.apk_filename,
            commit_sha=args.commit_sha,
            run_url=args.run_url,
            run_number=args.run_number,
            godot_version=args.godot_version,
        )
        args.body_output.parent.mkdir(parents=True, exist_ok=True)
        args.body_output.write_text(metadata.body, encoding="utf-8", newline="\n")
    except (OSError, ValueError) as error:
        error_parser.exit(1, f"error: {error}\n")

    for key, value in metadata.as_github_outputs().items():
        print(f"{key}={value}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

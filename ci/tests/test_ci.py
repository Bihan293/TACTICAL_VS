"""Unit tests for CI build metadata, export preset rendering and settings merge."""

from __future__ import annotations

import contextlib
import io
import tempfile
import unittest
from pathlib import Path

from ci import build_info
from ci import configure_godot_android as configure
from ci import generate_export_preset as preset
from ci import release_metadata


class BuildInfoTests(unittest.TestCase):
    def test_read_project_version(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project_file = Path(tmp) / "project.godot"
            project_file.write_text(
                "; comment\n"
                "[application]\n"
                'config/name="TACTICAL VS"\n'
                'config/version="0.1.0"\n'
                "\n"
                "[display]\n"
                "window/size/viewport_width=1280\n",
                encoding="utf-8",
            )
            self.assertEqual(build_info.read_project_version(project_file), "0.1.0")

    def test_read_project_version_fails_when_missing(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            project_file = Path(tmp) / "project.godot"
            project_file.write_text(
                '[application]\nconfig/name="X"\n', encoding="utf-8"
            )
            with self.assertRaises(ValueError):
                build_info.read_project_version(project_file)

    def test_dev_build_metadata(self) -> None:
        info = build_info.resolve_build_info("0.1.0", "branch", "main", 42)
        self.assertEqual(info.channel, "debug")
        self.assertFalse(info.is_release)
        self.assertEqual(info.version_name, "0.1.0-dev.42")
        self.assertEqual(info.version_code, 42)
        self.assertEqual(info.apk_filename, "TACTICAL_VS.apk")
        self.assertEqual(info.apk_path, "build/TACTICAL_VS.apk")
        self.assertEqual(info.release_tag, "v0.1.42")
        self.assertEqual(info.release_name, "TACTICAL VS v0.1.42")
        self.assertFalse(info.prerelease)
        self.assertTrue(info.make_latest)

    def test_release_build_metadata(self) -> None:
        info = build_info.resolve_build_info("0.1.0", "tag", "v1.2.3", 42)
        self.assertEqual(info.channel, "release")
        self.assertTrue(info.is_release)
        self.assertEqual(info.version_name, "1.2.3")
        self.assertEqual(info.version_code, 1_002_003)
        self.assertEqual(info.apk_filename, "TACTICAL_VS.apk")
        self.assertEqual(info.apk_path, "build/TACTICAL_VS.apk")
        self.assertEqual(info.release_tag, "v1.2.3")
        self.assertEqual(info.release_name, "TACTICAL VS v1.2.3")
        self.assertFalse(info.prerelease)
        self.assertTrue(info.make_latest)

    def test_release_version_code_edges(self) -> None:
        self.assertEqual(build_info.release_version_code(0, 0, 1), 1)
        self.assertEqual(build_info.release_version_code(0, 1, 0), 1000)
        self.assertEqual(build_info.release_version_code(10, 20, 30), 10_020_030)
        with self.assertRaises(ValueError):
            build_info.release_version_code(0, 0, 0)
        with self.assertRaises(ValueError):
            build_info.release_version_code(2000, 0, 0)
        with self.assertRaises(ValueError):
            build_info.release_version_code(0, 1000, 0)

    def test_dev_release_tag(self) -> None:
        self.assertEqual(build_info.dev_release_tag("0.1.0", 42), "v0.1.42")
        self.assertEqual(build_info.dev_release_tag("0.1", 42), "v0.1.42")
        for project_version in ("", "1", "v0.1.0", "01.2.0", "0.01.0"):
            with self.subTest(project_version=project_version):
                with self.assertRaises(ValueError):
                    build_info.dev_release_tag(project_version, 1)
        with self.assertRaises(ValueError):
            build_info.dev_release_tag("0.1.0", 0)

    def test_invalid_release_tags_are_rejected(self) -> None:
        invalid_tags = (
            "1.2.3",
            "v1.2",
            "v1.2.3-beta",
            "v0.0.0",
            "v2000.0.0",
            "v01.2.3",
            "v1.02.3",
            "v1.2.03",
            "v1.2.x",
        )
        for tag in invalid_tags:
            with self.subTest(tag=tag), self.assertRaises(ValueError):
                build_info.resolve_build_info("0.1.0", "tag", tag, 7)

    def test_run_number_must_be_positive(self) -> None:
        with self.assertRaises(ValueError):
            build_info.resolve_build_info("0.1.0", "branch", "main", 0)

    def test_github_outputs_use_lowercase_booleans(self) -> None:
        dev_info = build_info.resolve_build_info("0.1.0", "branch", "main", 5)
        release_info = build_info.resolve_build_info("0.1.0", "tag", "v0.2.0", 6)
        dev_outputs = dev_info.as_github_outputs()
        release_outputs = release_info.as_github_outputs()
        self.assertEqual(dev_outputs["is_release"], "false")
        self.assertEqual(dev_outputs["release_tag"], "v0.1.5")
        self.assertEqual(dev_outputs["prerelease"], "false")
        self.assertEqual(dev_outputs["make_latest"], "true")
        self.assertEqual(release_outputs["is_release"], "true")
        self.assertEqual(release_outputs["release_tag"], "v0.2.0")
        self.assertEqual(release_outputs["prerelease"], "false")
        self.assertEqual(release_outputs["make_latest"], "true")

    def test_cli_prints_github_outputs(self) -> None:
        buffer = io.StringIO()
        with contextlib.redirect_stdout(buffer):
            exit_code = build_info.main(
                [
                    "--project",
                    str(_repo_root() / "project.godot"),
                    "--ref-type",
                    "tag",
                    "--ref-name",
                    "v0.4.2",
                    "--run-number",
                    "9",
                ]
            )
        self.assertEqual(exit_code, 0)
        self.assertIn("channel=release", buffer.getvalue())
        self.assertIn("version_code=4002", buffer.getvalue())
        self.assertIn("release_tag=v0.4.2", buffer.getvalue())

    def test_cli_rejects_bad_tag(self) -> None:
        with contextlib.redirect_stderr(io.StringIO()):
            with self.assertRaises(SystemExit) as context:
                build_info.main(
                    [
                        "--project",
                        str(_repo_root() / "project.godot"),
                        "--ref-type",
                        "tag",
                        "--ref-name",
                        "v1.0",
                        "--run-number",
                        "9",
                    ]
                )
        self.assertEqual(context.exception.code, 1)


class ExportPresetTests(unittest.TestCase):
    def test_template_renders_expected_android_options(self) -> None:
        rendered = preset.render_export_preset(
            preset.DEFAULT_TEMPLATE.read_text(encoding="utf-8"),
            version_name="1.2.3",
            version_code=1_002_003,
        )
        expected_lines = (
            "[runnable_presets]",
            'Android="Android"',
            'name="Android"',
            'platform="Android"',
            'export_path="build/TACTICAL_VS.apk"',
            "gradle_build/use_gradle_build=false",
            "gradle_build/export_format=0",
            "architectures/armeabi-v7a=false",
            "architectures/arm64-v8a=true",
            "architectures/x86=false",
            "architectures/x86_64=false",
            "version/code=1002003",
            'version/name="1.2.3"',
            'package/unique_name="com.tacticalvs.game"',
            'package/name="TACTICAL VS"',
            "package/signed=true",
            "package/app_category=2",
            "package/show_in_app_library=true",
            "shader_baker/enabled=false",
            "screen/immersive_mode=true",
            "screen/edge_to_edge=false",
            "permissions/custom_permissions=PackedStringArray()",
        )
        lines = rendered.splitlines()
        for expected in expected_lines:
            with self.subTest(expected=expected):
                self.assertIn(expected, lines)
        self.assertNotIn("{{", rendered)
        self.assertNotIn("apk_expansion/", rendered)
        self.assertNotIn("keystore/", rendered)
        self.assertTrue(rendered.endswith("\n"))

    def test_unknown_and_missing_tokens_are_rejected(self) -> None:
        template_text = preset.DEFAULT_TEMPLATE.read_text(encoding="utf-8")
        with self.assertRaisesRegex(ValueError, "unknown template tokens"):
            preset.render_export_preset(
                template_text + "extra={{SURPRISE}}\n",
                version_name="1.0.0",
                version_code=1,
            )
        with self.assertRaisesRegex(ValueError, "missing tokens"):
            preset.render_export_preset(
                template_text.replace("{{PACKAGE_NAME}}", "fixed"),
                version_name="1.0.0",
                version_code=1,
            )

    def test_invalid_values_are_rejected(self) -> None:
        template_text = preset.DEFAULT_TEMPLATE.read_text(encoding="utf-8")
        invalid_cases = (
            {"version_name": '1.0.0"\n', "version_code": 1},
            {"version_name": "1.0.0", "version_code": 0},
            {"version_name": "1.0.0", "version_code": 1, "package_name": "BadPackage"},
        )
        for case in invalid_cases:
            with self.subTest(case=case), self.assertRaises(ValueError):
                preset.render_export_preset(template_text, **case)

    def test_generate_export_preset_writes_output(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            output_path = Path(tmp) / "export_presets.cfg"
            preset.generate_export_preset(
                preset.DEFAULT_TEMPLATE,
                output_path,
                version_name="0.1.0-dev.5",
                version_code=5,
            )
            text = output_path.read_text(encoding="utf-8")
        self.assertIn('version/name="0.1.0-dev.5"', text)
        self.assertIn("version/code=5", text)


class ReleaseMetadataTests(unittest.TestCase):
    def _release_kwargs(self) -> dict[str, object]:
        return {
            "is_release": True,
            "release_tag": "v1.2.3",
            "release_name": "TACTICAL VS v1.2.3",
            "prerelease": False,
            "make_latest": True,
            "version_name": "1.2.3",
            "version_code": "1002003",
            "apk_filename": "TACTICAL_VS.apk",
            "commit_sha": "abc123",
            "run_url": "https://github.com/example/game/actions/runs/77",
            "run_number": "77",
            "godot_version": "4.7.2",
        }

    def _dev_kwargs(self) -> dict[str, object]:
        kwargs = self._release_kwargs()
        kwargs.update(
            {
                "is_release": False,
                "release_tag": "v0.1.77",
                "release_name": "TACTICAL VS v0.1.77",
                "version_name": "0.1.0-dev.77",
                "version_code": "77",
            }
        )
        return kwargs

    def test_release_tag_regex_matches_build_info(self) -> None:
        self.assertEqual(
            release_metadata.RELEASE_TAG_RE.pattern,
            build_info.RELEASE_TAG_RE.pattern,
        )

    def test_release_metadata(self) -> None:
        metadata = release_metadata.build_release_metadata(**self._release_kwargs())
        self.assertEqual(metadata.tag, "v1.2.3")
        self.assertEqual(metadata.name, "TACTICAL VS v1.2.3")
        self.assertFalse(metadata.prerelease)
        self.assertTrue(metadata.make_latest)
        self.assertIn("## TACTICAL VS v1.2.3", metadata.body)
        self.assertIn("**TACTICAL_VS.apk**", metadata.body)
        self.assertIn("1.2.3 (version code 1002003)", metadata.body)
        self.assertIn("abc123", metadata.body)
        self.assertIn("Godot: 4.7.2", metadata.body)
        self.assertTrue(metadata.body.endswith("\n"))
        outputs = metadata.as_github_outputs()
        self.assertEqual(outputs["tag"], "v1.2.3")
        self.assertEqual(outputs["prerelease"], "false")
        self.assertEqual(outputs["make_latest"], "true")

    def test_dev_metadata(self) -> None:
        metadata = release_metadata.build_release_metadata(**self._dev_kwargs())
        self.assertEqual(metadata.tag, "v0.1.77")
        self.assertEqual(metadata.name, "TACTICAL VS v0.1.77")
        self.assertFalse(metadata.prerelease)
        self.assertTrue(metadata.make_latest)
        self.assertIn("## TACTICAL VS v0.1.77", metadata.body)
        self.assertIn("**TACTICAL_VS.apk**", metadata.body)
        self.assertIn("0.1.0-dev.77 (version code 77)", metadata.body)
        self.assertIn(
            "#77 (https://github.com/example/game/actions/runs/77)",
            metadata.body,
        )
        self.assertNotIn("rolling pre-release", metadata.body)
        outputs = metadata.as_github_outputs()
        self.assertEqual(outputs["tag"], "v0.1.77")
        self.assertEqual(outputs["prerelease"], "false")
        self.assertEqual(outputs["make_latest"], "true")

    def test_invalid_release_inputs_are_rejected(self) -> None:
        invalid_overrides = (
            {"release_tag": ""},
            {"release_tag": "1.2.3"},
            {"release_tag": "v1.2.3-beta"},
            {"release_tag": "v1.2.4"},
            {"release_name": " "},
            {"version_name": " "},
            {"version_code": "0"},
            {"version_code": "abc"},
            {"apk_filename": ""},
            {"godot_version": ""},
        )
        for override in invalid_overrides:
            kwargs = self._release_kwargs()
            kwargs.update(override)
            with self.subTest(override=override), self.assertRaises(ValueError):
                release_metadata.build_release_metadata(**kwargs)

    def test_dev_requires_run_metadata(self) -> None:
        for field in ("run_url", "run_number"):
            kwargs = self._dev_kwargs()
            kwargs[field] = ""
            with self.subTest(field=field), self.assertRaises(ValueError):
                release_metadata.build_release_metadata(**kwargs)

    def test_cli_writes_body_and_outputs(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            body_path = Path(tmp) / "nested" / "release_body.md"
            buffer = io.StringIO()
            with contextlib.redirect_stdout(buffer):
                exit_code = release_metadata.main(
                    [
                        "--is-release",
                        "false",
                        "--release-tag",
                        "v0.1.88",
                        "--release-name",
                        "TACTICAL VS v0.1.88",
                        "--prerelease",
                        "false",
                        "--make-latest",
                        "true",
                        "--version-name",
                        "0.1.0-dev.88",
                        "--version-code",
                        "88",
                        "--apk-filename",
                        "TACTICAL_VS.apk",
                        "--commit-sha",
                        "deadbeef",
                        "--run-url",
                        "https://github.com/example/game/actions/runs/88",
                        "--run-number",
                        "88",
                        "--godot-version",
                        "4.7.2",
                        "--body-output",
                        str(body_path),
                    ]
                )
            self.assertEqual(exit_code, 0)
            body = body_path.read_text(encoding="utf-8")
        self.assertIn("## TACTICAL VS v0.1.88", body)
        self.assertIn("deadbeef", body)
        self.assertIn("tag=v0.1.88", buffer.getvalue())
        self.assertIn("prerelease=false", buffer.getvalue())

    def test_cli_rejects_invalid_is_release(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            with contextlib.redirect_stderr(io.StringIO()):
                with self.assertRaises(SystemExit) as context:
                    release_metadata.main(
                        [
                            "--is-release",
                            "yes",
                            "--release-tag",
                            "v1.2.3",
                            "--release-name",
                            "TACTICAL VS v1.2.3",
                            "--prerelease",
                            "false",
                            "--make-latest",
                            "true",
                            "--version-name",
                            "1.2.3",
                            "--version-code",
                            "1",
                            "--apk-filename",
                            "TACTICAL_VS.apk",
                            "--commit-sha",
                            "deadbeef",
                            "--godot-version",
                            "4.7.2",
                            "--body-output",
                            str(Path(tmp) / "body.md"),
                        ]
                    )
        self.assertEqual(context.exception.code, 1)


class ConfigureGodotTests(unittest.TestCase):
    def _make_fake_toolchain(self, root: Path) -> configure.AndroidToolchain:
        android_sdk = root / "android-sdk"
        java_sdk = root / "jdk"
        keystore = root / "debug.keystore"
        (android_sdk / "platform-tools").mkdir(parents=True)
        (android_sdk / "platform-tools" / "adb").write_text("", encoding="utf-8")
        (android_sdk / "build-tools").mkdir()
        (java_sdk / "bin").mkdir(parents=True)
        (java_sdk / "bin" / "java").write_text("", encoding="utf-8")
        (java_sdk / "bin" / "keytool").write_text("", encoding="utf-8")
        keystore.write_text("fake", encoding="utf-8")
        return configure.AndroidToolchain(
            android_sdk=android_sdk,
            java_sdk=java_sdk,
            debug_keystore=keystore,
        )

    def test_parse_godot_minor(self) -> None:
        self.assertEqual(
            configure.parse_godot_minor("4.7.2.stable.official.abc123\n"), "4.7"
        )
        self.assertEqual(configure.parse_godot_minor("4.7.stable.termux"), "4.7")
        with self.assertRaises(ValueError):
            configure.parse_godot_minor("not-a-version")

    def test_editor_settings_path_uses_minor_version(self) -> None:
        path = configure.editor_settings_path(Path("/home/ci/.config"), "4.7")
        self.assertEqual(path, Path("/home/ci/.config/godot/editor_settings-4.7.tres"))

    def test_merge_creates_resource_and_preserves_existing_values(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            toolchain = self._make_fake_toolchain(Path(tmp))
            values = configure.android_editor_values(toolchain)

        fresh = configure.merge_editor_settings(None, values)
        self.assertIn('[gd_resource type="EditorSettings" format=3]', fresh)
        self.assertIn("[resource]", fresh)
        self.assertIn(
            f'export/android/android_sdk_path = "{toolchain.android_sdk}"', fresh
        )
        self.assertIn('export/android/debug_keystore_pass = "android"', fresh)

        existing = (
            '[gd_resource type="EditorSettings" format=3]\n'
            "\n"
            "[resource]\n"
            'interface/editor/localization/editor_language = "en"\n'
            f'export/android/android_sdk_path = "{toolchain.android_sdk}"\n'
            'export/android/debug_keystore_pass = "android"\n'
        )
        merged = configure.merge_editor_settings(existing, values)
        self.assertIn('interface/editor/localization/editor_language = "en"', merged)
        self.assertEqual(merged.count("export/android/android_sdk_path ="), 1)
        self.assertIn(f'export/android/java_sdk_path = "{toolchain.java_sdk}"', merged)
        self.assertEqual(merged, configure.merge_editor_settings(merged, values))

    def test_merge_rejects_resource_without_section(self) -> None:
        with self.assertRaises(ValueError):
            configure.merge_editor_settings("[gd_resource]\n", {})

    def test_validate_toolchain_reports_missing_build_tools(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            toolchain = self._make_fake_toolchain(Path(tmp))
            (toolchain.android_sdk / "build-tools").rmdir()
            with self.assertRaisesRegex(ValueError, "build-tools"):
                configure.validate_toolchain(toolchain)

    def test_cli_writes_settings_without_touching_real_config(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            toolchain = self._make_fake_toolchain(root)
            config_home = root / "config"
            buffer = io.StringIO()
            with contextlib.redirect_stdout(buffer):
                exit_code = configure.main(
                    [
                        "--android-sdk",
                        str(toolchain.android_sdk),
                        "--java-sdk",
                        str(toolchain.java_sdk),
                        "--debug-keystore",
                        str(toolchain.debug_keystore),
                        "--godot-version",
                        "4.7.2.stable.official.test",
                        "--config-home",
                        str(config_home),
                    ]
                )
            self.assertEqual(exit_code, 0)
            settings_file = config_home / "godot" / "editor_settings-4.7.tres"
            self.assertTrue(settings_file.is_file())
            text = settings_file.read_text(encoding="utf-8")
            self.assertIn(f'"{toolchain.android_sdk}"', text)
            self.assertIn(
                'export/android/debug_keystore_user = "androiddebugkey"', text
            )


def _repo_root() -> Path:
    return Path(__file__).resolve().parents[2]


if __name__ == "__main__":
    unittest.main()

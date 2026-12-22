#!/usr/bin/env python3
"""Unit tests for lib/cargo_patches.py."""

import json
import os
from pathlib import Path
import py_compile
import subprocess  # nosec B404 - test harness runs trusted local tools, always with shell=False
import sys
import tempfile
import tomllib
import unittest

ROOT = Path(__file__).resolve().parent.parent
PATCHES_SCRIPT = ROOT / "lib" / "cargo_patches.py"


class TestCargoPatches(unittest.TestCase):
    def test_script_exists_and_executable(self):
        self.assertTrue(PATCHES_SCRIPT.is_file(), f"{PATCHES_SCRIPT} does not exist")
        self.assertTrue(os.access(PATCHES_SCRIPT, os.X_OK), f"{PATCHES_SCRIPT} is not executable")

    def test_py_compile_syntax(self):
        compiled = py_compile.compile(str(PATCHES_SCRIPT), doraise=True)
        self.assertIsNotNone(compiled)

    def test_cli_usage_on_missing_args(self):
        result = subprocess.run(
            [sys.executable, str(PATCHES_SCRIPT)],
            capture_output=True,
            text=True, shell=False)  # nosec B603 -- trusted local tool, argv list, no shell
        self.assertEqual(result.returncode, 1)
        self.assertIn("Usage: cargo_patches.py", result.stderr)

    def test_patch_crates_io(self):
        with tempfile.TemporaryDirectory() as tmp_dir:
            cargo_toml = Path(tmp_dir) / "Cargo.toml"
            cargo_toml.write_text('[package]\nname = "test-pkg"\nversion = "0.1.0"\n')

            # 1. Add rfd patch
            cmd = [
                sys.executable,
                str(PATCHES_SCRIPT),
                "patch-crates-io",
                str(cargo_toml),
                "rfd",
                "vendor/rfd",
            ]
            res = subprocess.run(cmd, capture_output=True, text=True, shell=False)  # nosec B603 -- trusted local tool, argv list, no shell
            self.assertEqual(res.returncode, 0, res.stderr)

            doc = tomllib.loads(cargo_toml.read_text())
            self.assertIn("patch", doc)
            self.assertIn("crates-io", doc["patch"])
            self.assertEqual(doc["patch"]["crates-io"]["rfd"]["path"], "vendor/rfd")

            # 2. Add egui-winit with git_url patch
            cmd2 = [
                sys.executable,
                str(PATCHES_SCRIPT),
                "patch-crates-io",
                str(cargo_toml),
                "egui-winit",
                "vendor/egui-winit",
                "https://github.com/storytold/egui.git",
            ]
            res2 = subprocess.run(cmd2, capture_output=True, text=True, shell=False)  # nosec B603 -- trusted local tool, argv list, no shell
            self.assertEqual(res2.returncode, 0, res2.stderr)

            # 3. Idempotency check: run again, verify valid TOML and no duplicate entries
            res3 = subprocess.run(cmd2, capture_output=True, text=True, shell=False)  # nosec B603 -- trusted local tool, argv list, no shell
            self.assertEqual(res3.returncode, 0, res3.stderr)
            doc2 = tomllib.loads(cargo_toml.read_text())
            self.assertEqual(doc2["patch"]["crates-io"]["egui-winit"]["path"], "vendor/egui-winit")

    def _workspace_with_egui_winit_patch(self, src, patch_spec):
        cargo_toml = src / "Cargo.toml"
        cargo_toml.write_text(
            '[workspace]\nmembers = ["apps/*"]\n\n'
            '[workspace.dependencies]\negui = "0.37"\n\n'
            f"[patch.crates-io]\n{patch_spec}\n"
        )
        return cargo_toml

    def _run_ensure_workspace_dependencies(self, src, app):
        result = subprocess.run(
            [sys.executable, str(PATCHES_SCRIPT), "ensure-workspace-deps", str(src), app],
            capture_output=True,
            text=True,
            shell=False,
        )  # nosec B603 -- trusted local tool, argv list, no shell
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_ensure_workspace_dependencies_uses_pinned_fork_without_vendor(self):
        url = "https://github.com/storytold/egui.git"
        revisions = {
            "designcraft": "327a96f97134fe6b677b902a02534d4583043c4c",
            "effectcraft": "dab3e05b3ee4636814834c5d846e12ebcf133dc6",
        }
        for app, revision in revisions.items():
            with self.subTest(app=app), tempfile.TemporaryDirectory() as tmp_dir:
                src = Path(tmp_dir)
                cargo_toml = self._workspace_with_egui_winit_patch(
                    src,
                    f'egui-winit = {{ git = "{url}", rev = "{revision}" }}',
                )
                self._run_ensure_workspace_dependencies(src, app)

                dependencies = tomllib.loads(cargo_toml.read_text())["workspace"]["dependencies"]
                self.assertEqual(
                    dependencies["egui-winit"],
                    {"git": url, "rev": revision},
                )
                first_result = cargo_toml.read_text()
                self._run_ensure_workspace_dependencies(src, app)
                self.assertEqual(cargo_toml.read_text(), first_result)

    def test_ensure_workspace_dependencies_prefers_vendored_copy(self):
        with tempfile.TemporaryDirectory() as tmp_dir:
            src = Path(tmp_dir)
            (src / "vendor" / "egui-winit").mkdir(parents=True)
            cargo_toml = self._workspace_with_egui_winit_patch(
                src,
                'egui-winit = { git = "https://github.com/storytold/egui.git", rev = "deadbeef" }',
            )

            self._run_ensure_workspace_dependencies(src, "designcraft")

            dependencies = tomllib.loads(cargo_toml.read_text())["workspace"]["dependencies"]
            self.assertEqual(dependencies["egui-winit"], {"path": "vendor/egui-winit"})

    def test_ensure_workspace_dependencies_skips_unpinned_fork(self):
        with tempfile.TemporaryDirectory() as tmp_dir:
            src = Path(tmp_dir)
            cargo_toml = self._workspace_with_egui_winit_patch(
                src,
                'egui-winit = { git = "https://github.com/storytold/egui.git", branch = "main" }',
            )
            original = cargo_toml.read_text()

            self._run_ensure_workspace_dependencies(src, "designcraft")

            self.assertEqual(cargo_toml.read_text(), original)
            dependencies = tomllib.loads(original)["workspace"]["dependencies"]
            self.assertNotIn("egui-winit", dependencies)

    def _run_pinned_egui_winit_bridge_patch(self, src, crate_dir, revision):
        url = "https://github.com/storytold/egui.git"
        src.mkdir(parents=True, exist_ok=True)
        root_manifest = src / "Cargo.toml"
        if not root_manifest.exists():
            root_manifest.write_text(
                '[workspace]\nmembers = []\n\n'
                f'[patch.crates-io]\negui-winit = {{ git = "{url}", rev = "{revision}" }}\n'
            )
        crate_dir.mkdir(parents=True, exist_ok=True)
        crate_manifest = crate_dir / "Cargo.toml"
        if not crate_manifest.exists():
            crate_manifest.write_text('[package]\nname = "egui-winit"\nversion = "0.37.0"\n')
        (crate_dir / "src").mkdir(exist_ok=True)
        lib_rs = crate_dir / "src" / "lib.rs"
        if not lib_rs.exists():
            lib_rs.write_text("mod window_settings;\n")
        metadata = {
            "packages": [
                {
                    "name": "egui-winit",
                    "source": f"git+{url}?rev={revision}#{revision}",
                    "manifest_path": str(crate_dir / "Cargo.toml"),
                }
            ]
        }
        return subprocess.run(
            [
                sys.executable,
                str(PATCHES_SCRIPT),
                "patch-pinned-egui-winit-android-activity",
                str(src),
            ],
            input=json.dumps(metadata),
            capture_output=True,
            text=True,
            shell=False,
        )  # nosec B603 -- trusted local tool, argv list, no shell

    def test_patch_pinned_egui_winit_android_activity_is_scoped_and_idempotent(self):
        revisions = {
            "designcraft": "327a96f97134fe6b677b902a02534d4583043c4c",
            "effectcraft": "dab3e05b3ee4636814834c5d846e12ebcf133dc6",
        }
        for app, revision in revisions.items():
            with self.subTest(app=app), tempfile.TemporaryDirectory() as tmp_dir:
                src = Path(tmp_dir) / "workspace"
                crate_dir = Path(tmp_dir) / "cargo-checkout" / "egui-winit"
                first = self._run_pinned_egui_winit_bridge_patch(src, crate_dir, revision)
                self.assertEqual(first.returncode, 0, first.stderr)

                lib_rs = crate_dir / "src" / "lib.rs"
                bridge_rs = crate_dir / "src" / "android_activity.rs"
                lib_text = lib_rs.read_text()
                bridge_text = bridge_rs.read_text()
                self.assertEqual(lib_text.count("pub mod android_activity;"), 1)
                self.assertIn('#[cfg(target_os = "android")]\npub mod android_activity;', lib_text)
                self.assertIn("pub fn set_activity", bridge_text)
                self.assertIn("pub fn set_vm", bridge_text)
                self.assertIn("pub fn activity_raw", bridge_text)
                self.assertIn("pub fn vm_raw", bridge_text)
                self.assertNotIn("jni::", bridge_text)

                first_lib_text = lib_text
                first_bridge_text = bridge_text
                second = self._run_pinned_egui_winit_bridge_patch(src, crate_dir, revision)
                self.assertEqual(second.returncode, 0, second.stderr)
                self.assertEqual(lib_rs.read_text(), first_lib_text)
                self.assertEqual(bridge_rs.read_text(), first_bridge_text)

    def test_patch_pinned_egui_winit_android_activity_rejects_other_revisions(self):
        with tempfile.TemporaryDirectory() as tmp_dir:
            src = Path(tmp_dir) / "workspace"
            crate_dir = Path(tmp_dir) / "cargo-checkout" / "egui-winit"
            result = self._run_pinned_egui_winit_bridge_patch(
                src, crate_dir, "327a96f97134fe6b677b902a02534d4583043c4c"
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            original_lib = (crate_dir / "src" / "lib.rs").read_text()
            (crate_dir / "src" / "android_activity.rs").unlink()
            metadata = {
                "packages": [
                    {
                        "name": "egui-winit",
                        "source": "git+https://github.com/storytold/egui.git?rev=other#other",
                        "manifest_path": str(crate_dir / "Cargo.toml"),
                    }
                ]
            }
            result = subprocess.run(
                [
                    sys.executable,
                    str(PATCHES_SCRIPT),
                    "patch-pinned-egui-winit-android-activity",
                    str(src),
                ],
                input=json.dumps(metadata),
                capture_output=True,
                text=True,
                shell=False,
            )  # nosec B603 -- trusted local tool, argv list, no shell
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("Cargo metadata returned 0", result.stderr)
            self.assertEqual((crate_dir / "src" / "lib.rs").read_text(), original_lib)
            self.assertFalse((crate_dir / "src" / "android_activity.rs").exists())

    def test_patch_egui_dock(self):
        with tempfile.TemporaryDirectory() as tmp_dir:
            src = Path(tmp_dir)
            cargo_toml = src / "Cargo.toml"
            cargo_toml.write_text('[workspace]\nmembers = ["apps/*"]\n\n[workspace.dependencies]\nfoo = "1.0"\n')

            cmd = [
                sys.executable,
                str(PATCHES_SCRIPT),
                "patch-egui-dock",
                str(src),
            ]
            res = subprocess.run(cmd, capture_output=True, text=True, shell=False)  # nosec B603 -- trusted local tool, argv list, no shell
            self.assertEqual(res.returncode, 0, res.stderr)

            doc = tomllib.loads(cargo_toml.read_text())
            self.assertIn("egui_dock", doc["workspace"]["dependencies"])
            self.assertEqual(
                doc["workspace"]["dependencies"]["egui_dock"]["path"],
                "vendor/egui_dock",
            )

    def test_strip_winit_wayland(self):
        with tempfile.TemporaryDirectory() as tmp_dir:
            src = Path(tmp_dir)
            winit_dir = src / "vendor" / "winit"
            winit_dir.mkdir(parents=True, exist_ok=True)
            winit_toml = winit_dir / "Cargo.toml"
            winit_toml.write_text(
                """[package]
name = "winit"

[features]
default = [
    "x11",
    "wayland",
]
wayland = [
    "sctk-adwaita",
    "crossfont",
]
wayland-dlopen = []
"""
            )

            cmd = [
                sys.executable,
                str(PATCHES_SCRIPT),
                "strip-winit-wayland",
                str(src),
            ]
            res = subprocess.run(cmd, capture_output=True, text=True, shell=False)  # nosec B603 -- trusted local tool, argv list, no shell
            self.assertEqual(res.returncode, 0, res.stderr)

            doc = tomllib.loads(winit_toml.read_text())
            self.assertNotIn("wayland", doc["features"].get("default", []))
            self.assertEqual(doc["features"]["wayland"], [])


if __name__ == "__main__":
    unittest.main()

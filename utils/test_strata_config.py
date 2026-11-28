import importlib.util
import json
from pathlib import Path
import tempfile
import unittest


spec = importlib.util.spec_from_file_location(
    "strata_config", Path(__file__).with_name("strata-config.py")
)
assert spec is not None and spec.loader is not None
strata_config = importlib.util.module_from_spec(spec)
spec.loader.exec_module(strata_config)


class StrataConfigTests(unittest.TestCase):
    def setUp(self) -> None:
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.config_path = Path(self.directory.name) / "config.json"

    def test_migrates_only_legacy_engine_path_and_preserves_user_settings(self) -> None:
        config = {
            "strata": {
                "rocm_bin": "/opt/strata-engine/strata",
                "runtime": "qwen",
                "backend": "rocm",
                "args": "--custom",
            },
            "flm": {"runtime": "xrt", "prefer_system": True, "server_bin": "v1.2.3"},
            "llamacpp": {"backend": "vulkan", "vulkan_bin": "b1234"},
        }
        self.config_path.write_text(json.dumps(config))

        strata_config.remove_legacy_engine_override(self.config_path)

        del config["strata"]["rocm_bin"]
        self.assertEqual(json.loads(self.config_path.read_text()), config)
        config["flm"]["server_bin"] = "v1.2.4"
        config["flm"]["prefer_system"] = False
        config["llamacpp"]["backend"] = "rocm"
        self.config_path.write_text(json.dumps(config))
        contents = self.config_path.read_bytes()
        strata_config.remove_legacy_engine_override(self.config_path)
        self.assertEqual(self.config_path.read_bytes(), contents)

    def test_does_not_rewrite_user_engine_choices(self) -> None:
        for engine in ("builtin", "latest", "v0.2.24", "/custom/strata"):
            with self.subTest(engine=engine):
                contents = json.dumps({"strata": {"rocm_bin": engine}})
                self.config_path.write_text(contents)
                strata_config.remove_legacy_engine_override(self.config_path)
                self.assertEqual(self.config_path.read_text(), contents)

    def test_missing_config_is_not_created(self) -> None:
        strata_config.remove_legacy_engine_override(self.config_path)
        self.assertFalse(self.config_path.exists())

    def test_removes_empty_legacy_section(self) -> None:
        self.config_path.write_text(
            json.dumps({"strata": {"rocm_bin": "/opt/strata-engine/strata"}})
        )
        strata_config.remove_legacy_engine_override(self.config_path)
        self.assertEqual(json.loads(self.config_path.read_text()), {})

    def test_invalid_config_fails_without_overwriting_it(self) -> None:
        for contents in ("{invalid", "[]"):
            with self.subTest(contents=contents):
                self.config_path.write_text(contents)
                with self.assertRaises((json.JSONDecodeError, ValueError)):
                    strata_config.remove_legacy_engine_override(self.config_path)
                self.assertEqual(self.config_path.read_text(), contents)


if __name__ == "__main__":
    unittest.main()

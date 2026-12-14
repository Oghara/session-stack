"""Verify lock policy without probing any live biometric hardware."""
import importlib.util
from pathlib import Path
import sys
import unittest
from unittest import mock


scripts = Path(__file__).resolve().parents[2] / "scripts"
spec = importlib.util.spec_from_file_location("lock_settings", scripts / "lock-settings.py")
settings = importlib.util.module_from_spec(spec)
with mock.patch.object(sys, "path", [str(scripts), *sys.path]):
    spec.loader.exec_module(settings)


class LockMethodPolicyTests(unittest.TestCase):
    def test_biometric_only_profiles_are_preview_only(self):
        with mock.patch.object(settings, "authentication_capabilities") as probe:
            for method in ("face", "fingerprint"):
                with self.subTest(method=method):
                    self.assertEqual(settings.resolve(method, preview=True), [method])
                    with self.assertRaisesRegex(ValueError, "requires password"):
                        settings.resolve(method)
            probe.assert_not_called()

    def test_password_disabled_in_local_settings_is_refused_before_probe(self):
        profile = {"password": False, "face": "auto", "fingerprint": "auto"}
        with mock.patch.object(settings, "load_settings", return_value=profile), \
                mock.patch.object(settings, "authentication_capabilities") as probe:
            with self.assertRaisesRegex(ValueError, "requires password"):
                settings.resolve(None)
            probe.assert_not_called()

    def test_missing_auto_devices_preserve_password(self):
        profile = {"password": True, "face": "auto", "fingerprint": "auto"}
        missing = {"face": False, "fingerprint": False}
        with mock.patch.object(settings, "load_settings", return_value=profile), \
                mock.patch.object(settings, "authentication_capabilities", return_value=missing):
            self.assertEqual(settings.resolve(None), ["password"])

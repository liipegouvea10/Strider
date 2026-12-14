import json
from pathlib import Path
import tempfile
import unittest
from preparar_ios import prepare

class PreparacaoIosTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.project = self.root / 'ios/Runner.xcodeproj/project.pbxproj'
        self.project.parent.mkdir(parents=True)
        self.project.write_text('PRODUCT_BUNDLE_IDENTIFIER = com.example.strider;\n'
            'PRODUCT_BUNDLE_IDENTIFIER = com.example.strider.StriderLiveActivity;\n'
            'PRODUCT_BUNDLE_IDENTIFIER = com.example.strider.RunnerTests;\n')

    def test_identity_includes_extension_and_tests(self):
        prepare(self.root, {'IOS_BUNDLE_ID': 'com.felipegouvea.strider'})
        text = self.project.read_text()
        self.assertNotIn('com.example.strider', text)
        self.assertIn('com.felipegouvea.strider.StriderLiveActivity', text)
        self.assertIn('com.felipegouvea.strider.RunnerTests', text)

    def test_credentials_are_not_written_to_dart_defines(self):
        f = prepare(self.root, {'APP_STORE_CONNECT_PRIVATE_KEY':'private',
            'MAPBOX_ACCESS_TOKEN':'pk.test', 'RC_IOS_PUBLIC_KEY':'appl_test'})
        values = json.loads(f.read_text())
        self.assertNotIn('APP_STORE_CONNECT_PRIVATE_KEY', values)
        self.assertEqual(values['RC_IOS_PUBLIC_KEY'], 'appl_test')

    def test_signed_build_requires_maps_configuration(self):
        with self.assertRaises(ValueError):
            prepare(self.root, {'IOS_SIGNED_BUILD':'true'})

    def test_unsigned_build_can_verify_compilation_before_account_setup(self):
        self.assertTrue(prepare(self.root, {}).exists())

if __name__ == '__main__':
    unittest.main()

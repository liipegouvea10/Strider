"""Guard the native scene configuration required by the iOS 27 SDK."""
from pathlib import Path
import plistlib
import unittest


ROOT = Path(__file__).resolve().parents[2]


class IosLaunchTest(unittest.TestCase):
    def test_scene_connects_the_flutter_controller_and_existing_delegate(self):
        with (ROOT / 'ios/Runner/Info.plist').open('rb') as source:
            info = plistlib.load(source)
        manifest = info['UIApplicationSceneManifest']
        self.assertFalse(manifest['UIApplicationSupportsMultipleScenes'])
        scenes = manifest['UISceneConfigurations']['UIWindowSceneSessionRoleApplication']
        self.assertEqual(len(scenes), 1)
        scene = scenes[0]
        self.assertEqual(scene['UISceneClassName'], 'UIWindowScene')
        self.assertEqual(scene['UISceneDelegateClassName'], '$(PRODUCT_MODULE_NAME).SceneDelegate')
        self.assertEqual(scene['UISceneStoryboardFile'], 'Main')
        delegate = (ROOT / 'ios/Runner/SceneDelegate.swift').read_text()
        self.assertIn('class SceneDelegate: FlutterSceneDelegate', delegate)
        project = (ROOT / 'ios/Runner.xcodeproj/project.pbxproj').read_text()
        self.assertIn('SceneDelegate.swift in Sources', project)
        storyboard = (ROOT / 'ios/Runner/Base.lproj/Main.storyboard').read_text()
        self.assertIn('customClass="FlutterViewController"', storyboard)


if __name__ == '__main__':
    unittest.main()

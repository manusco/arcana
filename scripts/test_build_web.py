import json
from pathlib import Path
import tempfile
import unittest

from build_web import TARGETS, configure_release


class ReleaseContractTest(unittest.TestCase):
    def fixture(self, path, base):
        (path / 'index.html').write_text(
            f'<base href="{base}">'
            '<link rel="canonical" href="https://arcana.23moments.com/">'
            'https://arcana.23moments.com/og-image.png'
            '<script src="flutter_bootstrap.js" async></script>')
        (path / 'manifest.json').write_text('{"start_url":".","icons":[{"src":"favicon.png"}]}')
        for file in ('flutter_bootstrap.js', 'main.dart.js', 'favicon.png', 'og-image.png'):
            (path / file).touch()
        (path / 'flutter_bootstrap.js').write_text('{"useLocalCanvasKit":true}')

    def test_release_targets(self):
        for target, (base, url) in TARGETS.items():
            with self.subTest(target=target), tempfile.TemporaryDirectory() as tmp:
                output = Path(tmp)
                self.fixture(output, base)
                configure_release(output, target)
                html = (output / 'index.html').read_text()
                self.assertIn(url + 'og-image.png', html)
                self.assertIn(f'<link rel="canonical" href="{url}">', html)
                recovery = (output / 'recovery/index.html').read_text()
                self.assertIn(f'<base href="{base}">', recovery)
                self.assertIn(f'<link rel="canonical" href="{url}recovery/">', recovery)
                self.assertIn('noindex, follow', recovery)
                if target == 'legacy':
                    self.assertIn('recovery/entry.js', recovery)
                    self.assertTrue((output / 'recovery/entry.js').is_file())
                    self.assertIn('registration.unregister()', (output / 'flutter_service_worker.js').read_text())
                else:
                    self.assertIn('flutter_bootstrap.js', recovery)
                    self.assertFalse((output / 'recovery/entry.js').exists())
                manifest = json.loads((output / 'manifest.json').read_text())
                self.assertEqual(manifest['scope'], base)
                self.assertEqual(manifest['start_url'], base)
                self.assertEqual(manifest['id'], base)
                headers = (output / '.htaccess').read_text()
                self.assertIn('no-cache', headers)
                self.assertIn('Options -Indexes', headers)
                self.assertIn('Require all denied', headers)
                self.assertIn('<Files ".arcana-upload-*">\n  Require all denied\n</Files>', headers)
                self.assertIn('X-Content-Type-Options "nosniff"', headers)
                self.assertIn("frame-ancestors 'none'", headers)

    def test_missing_manifest_icon_rejected_before_metadata_changes(self):
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp)
            self.fixture(output, '/play/arcana/')
            (output / 'manifest.json').write_text('{"icons":[{"src":"missing.png"}]}')
            original = (output / 'index.html').read_text()
            with self.assertRaisesRegex(ValueError, 'PWA icon'):
                configure_release(output, 'studio')
            self.assertEqual((output / 'index.html').read_text(), original)

    def test_remote_renderer_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp)
            self.fixture(output, '/play/arcana/')
            (output / 'flutter_bootstrap.js').write_text('{"useLocalCanvasKit":false}')
            with self.assertRaisesRegex(ValueError, 'local CanvasKit'):
                configure_release(output, 'studio')

    def test_wrong_base_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            output = Path(tmp)
            self.fixture(output, '/')
            with self.assertRaises(ValueError):
                configure_release(output, 'studio')


if __name__ == '__main__':
    unittest.main()

import json
from io import BytesIO
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from PIL import Image
import dashboard


class DashboardTests(unittest.TestCase):
    def setUp(self):
        self.cfg = dashboard.configuration(dashboard.ROOT / 'config.example.json')

    def test_native_png_and_overflowing_tasks(self):
        current, status = dashboard.weather(self.cfg, Path('unused'), demo=True)
        png = dashboard.render(self.cfg, [{'text': 'Long task ' * 100}] * 20, current, status)
        with Image.open(BytesIO(png)) as image:
            self.assertEqual(image.size, (600, 800))
            self.assertEqual(image.mode, 'L')

    def test_outage_uses_matching_cache_only(self):
        with tempfile.TemporaryDirectory() as folder:
            cache = Path(folder) / 'weather.json'
            current, _ = dashboard.weather(self.cfg, cache, demo=True)
            key = [self.cfg[k] for k in ('latitude', 'longitude', 'temperature_unit', 'timezone')]
            cache.write_text(json.dumps(dict(key=key, fetched=0, current=current)))
            with patch('dashboard.urlopen', side_effect=OSError('offline')):
                value, status = dashboard.weather(self.cfg, cache)
                self.assertEqual(value, current)
                self.assertEqual(status, 'OFFLINE / CACHED')
                self.cfg['latitude'] = 0
                value, status = dashboard.weather(self.cfg, cache)
                self.assertIsNone(value)
                self.assertEqual(status, 'WEATHER UNAVAILABLE')

    def test_unavailable_weather_still_renders_tasks(self):
        png = dashboard.render(self.cfg, [], None, 'WEATHER UNAVAILABLE')
        self.assertTrue(png.startswith(b'\x89PNG'))


if __name__ == '__main__':
    unittest.main()

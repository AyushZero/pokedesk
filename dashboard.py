"""Local Kindle Desk renderer and narrowly scoped HTTP image server."""
import argparse
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, HTTPServer
from io import BytesIO
import json
from pathlib import Path
import time
from urllib.parse import urlencode
from urllib.request import urlopen
from zoneinfo import ZoneInfo

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent


def read_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8-sig"))


def configuration(path):
    cfg = read_json(path)
    if not 320 <= int(cfg['width']) <= 2400 or not 480 <= int(cfg['height']) <= 3200:
        raise ValueError('Unsupported screen dimensions')
    if not -90 <= float(cfg['latitude']) <= 90 or not -180 <= float(cfg['longitude']) <= 180:
        raise ValueError('Invalid coordinates')
    if cfg['temperature_unit'] not in ('celsius', 'fahrenheit'):
        raise ValueError('temperature_unit must be celsius or fahrenheit')
    if not 1 <= float(cfg['weather_cache_minutes']) <= 1440:
        raise ValueError('Weather cache duration must be 1–1440 minutes')
    ZoneInfo(cfg['timezone'])
    return cfg


def weather(cfg, cache_path, demo=False):
    if demo:
        return {'temperature_2m': 22, 'apparent_temperature': 21, 'weather_code': 1,
                'relative_humidity_2m': 45, 'time': 'DEMO'}, 'SAMPLE DATA'
    key = [cfg[k] for k in ('latitude', 'longitude', 'temperature_unit', 'timezone')]
    cached = None
    try:
        candidate = read_json(cache_path)
        if candidate['key'] == key:
            cached = candidate
            if time.time() - cached['fetched'] < cfg['weather_cache_minutes'] * 60:
                return cached['current'], ''
    except (OSError, ValueError, KeyError, TypeError):
        pass
    query = urlencode(dict(latitude=cfg['latitude'], longitude=cfg['longitude'],
                           temperature_unit=cfg['temperature_unit'], timezone=cfg['timezone'],
                           current='temperature_2m,apparent_temperature,weather_code,relative_humidity_2m'))
    try:
        with urlopen('https://api.open-meteo.com/v1/forecast?' + query, timeout=10) as response:
            current = json.load(response)['current']
        for field in ('temperature_2m', 'apparent_temperature', 'weather_code', 'relative_humidity_2m', 'time'):
            if current.get(field) is None:
                raise ValueError('Incomplete weather response')
        payload = dict(key=key, fetched=time.time(), current=current)
        cache_path.parent.mkdir(parents=True, exist_ok=True)
        temporary = cache_path.with_suffix('.tmp')
        temporary.write_text(json.dumps(payload), encoding='utf-8')
        temporary.replace(cache_path)
        return current, ''
    except (OSError, ValueError, KeyError, TypeError):
        return (cached['current'], 'OFFLINE / CACHED') if cached else (None, 'WEATHER UNAVAILABLE')


def condition(code):
    if code == 0: return 'Clear sky'
    if code in (1, 2): return 'Partly cloudy'
    if code == 3: return 'Overcast'
    if code in (45, 48): return 'Fog'
    if code in (51, 53, 55, 56, 57): return 'Drizzle'
    if code in (61, 63, 65, 66, 67, 80, 81, 82): return 'Rain'
    if code in (71, 73, 75, 77, 85, 86): return 'Snow'
    if code in (95, 96, 99): return 'Thunderstorms'
    return 'Conditions unavailable'


def font(size, cfg):
    candidates = [cfg.get('font_path'), 'C:/Windows/Fonts/arial.ttf',
                  '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
                  '/System/Library/Fonts/Supplemental/Arial.ttf']
    for candidate in filter(None, candidates):
        try: return ImageFont.truetype(candidate, size)
        except OSError: pass
    return ImageFont.load_default(size=size)


def render(cfg, tasks, current, status, now=None):
    # Design at native 600x800, scale for other panels/orientations.
    canvas = Image.new('L', (600, 800), 255)
    draw = ImageDraw.Draw(canvas)
    now = now or datetime.now(ZoneInfo(cfg['timezone']))

    def label(x, y, value, size=20, limit=536):
        value = str(value).replace('\n', ' ')
        f = font(size, cfg)
        while value and draw.textlength(value, font=f) > limit:
            value = value[:-2].rstrip() + '…'
        draw.text((x, y), value, font=f, fill=0)

    label(32, 25, 'KINDLE DESK', 16)
    label(32, 57, now.strftime('%A'), 38)
    label(32, 108, now.strftime('%d %B %Y'), 22)
    draw.line((32, 150, 568, 150), fill=0, width=2)
    label(32, 170, cfg['city'].upper(), 18)
    if current:
        unit = 'C' if cfg['temperature_unit'] == 'celsius' else 'F'
        label(32, 201, f"{current['temperature_2m']:.0f}°{unit}", 58)
        label(265, 215, condition(current['weather_code']), 23, 300)
        label(265, 250, f"Feels {current['apparent_temperature']:.0f}° · RH {current['relative_humidity_2m']}%", 17, 300)
        label(32, 285, f"Weather {current['time']}  {status}", 14)
    else:
        label(32, 218, 'Weather unavailable', 30)
        label(32, 282, 'Will retry on the next refresh.', 17)
    draw.line((32, 324, 568, 324), fill=0, width=2)
    remaining = sum(not task.get('done', False) for task in tasks)
    label(32, 345, f'TODAY / {remaining} TO DO', 18)
    for index, task in enumerate(tasks[:6]):
        y = 391 + index * 44
        draw.rectangle((33, y + 3, 51, y + 21), outline=0, width=2)
        if task.get('done', False):
            draw.line((36, y + 11, 41, y + 17, 49, y + 6), fill=0, width=2)
        label(67, y, task['text'], 22, 498)
    if not tasks:
        label(32, 402, 'A clear page. Add something meaningful.', 22)
    if len(tasks) > 6:
        label(32, 660, f'+ {len(tasks) - 6} more in your task file', 15)
    draw.line((32, 696, 568, 696), fill=0, width=2)
    label(32, 711, cfg.get('note', ''), 20)
    label(32, 759, f"Updated {now:%H:%M} · Open-Meteo · {status or 'Kindle Desk'}", 13)
    canvas = canvas.resize((int(cfg['width']), int(cfg['height'])), Image.Resampling.LANCZOS)
    result = BytesIO()
    canvas.save(result, format='PNG')
    return result.getvalue()


def build(args):
    cfg = configuration(args.config)
    tasks = read_json(args.todos)
    if not isinstance(tasks, list) or any(not isinstance(t, dict) or not isinstance(t.get('text'), str)
                                         or not isinstance(t.get('done', False), bool) for t in tasks):
        raise ValueError('Tasks must be a list of {text: string, done: boolean}')
    current, status = weather(cfg, ROOT / 'data/weather.json', args.demo)
    return render(cfg, tasks, current, status)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('command', choices=['render', 'serve'])
    parser.add_argument('--config', type=Path, default=ROOT / 'config.local.json')
    parser.add_argument('--todos', type=Path, default=ROOT / 'data/todos.json')
    parser.add_argument('--output', type=Path, default=ROOT / 'output/dashboard.png')
    parser.add_argument('--demo', action='store_true')
    parser.add_argument('--bind', default='127.0.0.1')
    parser.add_argument('--port', type=int, default=8080)
    args = parser.parse_args()
    if args.command == 'render':
        png = build(args)
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_bytes(png)
        print(args.output)
        return

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            route = self.path.split('?', 1)[0]
            if route not in ('/', '/dashboard.png'):
                self.send_error(404)
                return
            try:
                if route == '/':
                    body = b'<!doctype html><meta name="viewport" content="width=device-width"><meta http-equiv="refresh" content="300"><title>Kindle Desk</title><body style="margin:0;background:#ddd;text-align:center"><img style="max-width:100%;height:auto" src="/dashboard.png" alt="Kindle Desk dashboard">'
                    mime = 'text/html; charset=utf-8'
                else:
                    body, mime = build(args), 'image/png'
            except Exception as error:
                print(f'Render failed: {error}')
                self.send_error(503, 'Dashboard unavailable; check host configuration')
                return
            self.send_response(200)
            self.send_header('Content-Type', mime)
            self.send_header('Content-Length', str(len(body)))
            self.send_header('Cache-Control', 'no-store')
            self.end_headers()
            self.wfile.write(body)

    print(f'Kindle Desk: http://{args.bind}:{args.port} (Ctrl+C to stop)')
    from desk_api import handler
    print('Browser pairing key: data/api-token.txt')
    try:
        HTTPServer((args.bind, args.port), handler(Handler, args)).serve_forever()
    except KeyboardInterrupt:
        pass


if __name__ == '__main__':
    main()

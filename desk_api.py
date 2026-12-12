"""Persistent task API shared by KOReader and the browser dashboard."""
import hmac
import json
from pathlib import Path
import secrets
import uuid
from datetime import datetime
from zoneinfo import ZoneInfo


def save(path, value):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix('.tmp')
    tmp.write_text(json.dumps(value, ensure_ascii=False, indent=2), encoding='utf-8')
    tmp.replace(path)


def token_for(path):
    path = Path(path)
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(secrets.token_urlsafe(32), encoding='ascii')
    return path.read_text().strip()


class Store:
    def __init__(self, args):
        self.args = args

    def tasks(self):
        from dashboard import read_json
        tasks = read_json(self.args.todos)
        if not isinstance(tasks, list):
            raise ValueError('Task file must contain a list')
        changed, ids = False, set()
        for task in tasks:
            if not isinstance(task, dict) or not isinstance(task.get('text'), str):
                raise ValueError('Invalid task')
            if not isinstance(task.get('done', False), bool):
                raise ValueError('Invalid task completion value')
            if not task.get('id') or task['id'] in ids:
                task['id'] = uuid.uuid4().hex
                changed = True
            task.setdefault('done', False)
            ids.add(task['id'])
        if changed:
            save(self.args.todos, tasks)
        return tasks

    def mutate(self, request):
        action = request.get('action')
        if action == 'note':
            from dashboard import read_json
            note = request.get('text')
            if not isinstance(note, str) or len(note) > 200:
                raise ValueError('Note must be at most 200 characters')
            cfg = read_json(self.args.config)
            cfg['note'] = note.strip()
            save(self.args.config, cfg)
            return
        tasks = self.tasks()
        if action == 'add':
            text = request.get('text', '')
            if not isinstance(text, str) or not text.strip() or len(text) > 200:
                raise ValueError('Enter a task of 1–200 characters')
            tasks.append(dict(id=uuid.uuid4().hex, text=text.strip(), done=False))
        elif action in ('set_done', 'edit', 'delete'):
            task = next((t for t in tasks if t['id'] == request.get('id')), None)
            if task is None:
                raise ValueError('Task no longer exists. Refresh the dashboard.')
            if action == 'set_done':
                if not isinstance(request.get('done'), bool):
                    raise ValueError('done must be boolean')
                task['done'] = request['done']
            elif action == 'delete':
                tasks.remove(task)
            else:
                text = request.get('text', '')
                if not isinstance(text, str) or not text.strip() or len(text) > 200:
                    raise ValueError('Enter a task of 1–200 characters')
                task['text'] = text.strip()
        else:
            raise ValueError('Unknown action')
        save(self.args.todos, tasks)

    def state(self):
        from dashboard import configuration, weather, condition, ROOT
        cfg = configuration(self.args.config)
        current, status = weather(cfg, ROOT / 'data/weather.json', self.args.demo)
        now = datetime.now(ZoneInfo(cfg['timezone']))
        description = 'Weather unavailable'
        observed = ''
        if current:
            unit = 'C' if cfg['temperature_unit'] == 'celsius' else 'F'
            description = f"{current['temperature_2m']:.0f}°{unit} · {condition(current['weather_code'])}\nFeels {current['apparent_temperature']:.0f}° · Humidity {current['relative_humidity_2m']}%"
            observed = str(current['time'])
        return dict(tasks=self.tasks(), city=cfg['city'], date=now.strftime('%A, %d %B %Y'),
                    weather=description, weather_time=observed, weather_status=status,
                    updated=now.strftime('%H:%M'), note=cfg.get('note', ''),
                    utc_offset_seconds=int(now.utcoffset().total_seconds()))


def handler(base, args):
    from dashboard import ROOT
    store = Store(args)
    token = token_for(ROOT / 'data/api-token.txt')

    class APIHandler(base):
        def respond(self, status, data):
            body = json.dumps(data, ensure_ascii=False).encode('utf-8')
            self.send_response(status)
            self.send_header('Content-Type', 'application/json; charset=utf-8')
            self.send_header('Content-Length', str(len(body)))
            self.send_header('Cache-Control', 'no-store')
            self.end_headers()
            self.wfile.write(body)

        def authorized(self):
            supplied = self.headers.get('X-Kindle-Token', '')
            return hmac.compare_digest(supplied.encode(), token.encode())

        def do_GET(self):
            route = self.path.split('?', 1)[0]
            if route == '/api/state':
                if not self.authorized():
                    return self.respond(401, dict(error='Pairing key required'))
                try:
                    return self.respond(200, store.state())
                except Exception as error:
                    print(f'State failed: {error}')
                    return self.respond(503, dict(error='Unable to load dashboard data'))
            if route == '/':
                body = (ROOT / 'web.html').read_bytes()
                self.send_response(200)
                self.send_header('Content-Type', 'text/html; charset=utf-8')
                self.send_header('Content-Length', str(len(body)))
                self.send_header('Cache-Control', 'no-store')
                self.end_headers()
                self.wfile.write(body)
                return
            return super().do_GET()

        def do_POST(self):
            if self.path != '/api/action':
                return self.respond(404, dict(error='Not found'))
            if not self.authorized():
                return self.respond(401, dict(error='Pairing key required'))
            try:
                length = int(self.headers.get('Content-Length', '0'))
                if not 0 < length <= 8192:
                    raise ValueError('Invalid request size')
                request = json.loads(self.rfile.read(length))
                if not isinstance(request, dict):
                    raise ValueError('Expected an object')
                store.mutate(request)
                # Keep write acknowledgement independent of weather retrieval.
                return self.respond(200, dict(ok=True))
            except (ValueError, TypeError) as error:
                return self.respond(400, dict(error=str(error)))
            except OSError:
                return self.respond(503, dict(error='Unable to save changes'))

    return APIHandler

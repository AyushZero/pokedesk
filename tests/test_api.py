import json
from pathlib import Path
import tempfile
from types import SimpleNamespace
import unittest
from desk_api import Store, save


class TaskStoreTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        root = Path(self.temp.name)
        self.args = SimpleNamespace(todos=root / 'tasks.json', config=root / 'config.json')
        save(self.args.todos, [dict(text='Original task', done=False)])
        save(self.args.config, dict(city='New Delhi', note='Old note'))
        self.store = Store(self.args)

    def test_persistent_task_lifecycle_and_stable_identity(self):
        original = self.store.tasks()[0]['id']
        self.store.mutate(dict(action='add', text='Second task'))
        added = self.store.tasks()[1]['id']
        self.store.mutate(dict(action='set_done', id=original, done=True))
        self.store.mutate(dict(action='set_done', id=original, done=True))
        self.store.mutate(dict(action='edit', id=added, text='Changed task'))
        self.store.mutate(dict(action='delete', id=original))
        self.assertEqual(Store(self.args).tasks(), [dict(id=added, text='Changed task', done=False)])

    def test_invalid_edits_preserve_saved_tasks(self):
        task = self.store.tasks()[0]
        before = self.args.todos.read_bytes()
        for request in [dict(action='edit', id=task['id'], text=' '),
                        dict(action='set_done', id=task['id'], done='false'),
                        dict(action='delete', id='missing'), dict(action='add', text='x' * 201)]:
            with self.assertRaises(ValueError):
                self.store.mutate(request)
            self.assertEqual(before, self.args.todos.read_bytes())

    def test_note_preserves_other_configuration(self):
        self.store.mutate(dict(action='note', text='New note'))
        self.assertEqual(json.loads(self.args.config.read_text()), dict(city='New Delhi', note='New note'))

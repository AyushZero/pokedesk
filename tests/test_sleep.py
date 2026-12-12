"""Run with optional `pip install lupa`; no Kindle is suspended by these tests."""
import unittest
from pathlib import Path

try:
    from lupa import LuaRuntime
except ImportError:
    LuaRuntime = None


@unittest.skipIf(LuaRuntime is None, 'Install lupa for Lua sleep-control tests')
class SleepTests(unittest.TestCase):
    def setUp(self):
        self.lua = LuaRuntime()
        self.lua.execute('''
            image_present=true; supported=true; suspended=0; saved={}; messages={}
            local widget={}
            function widget:extend(t) return setmetatable(t,{__index=self}) end
            function widget:new(t) return t end
            local manager={event_handlers={Suspend=function() end}}
            function manager:suspend() suspended=suspended+1 end
            function manager:show(t) messages[#messages+1]=t.text end
            local device={screen={getWidth=function() return 800 end,getHeight=function() return 600 end}}
            function device:supportsScreensaver() return supported end
            function require(name)
                if name=='device' then return device end
                if name=='ui/uimanager' then return manager end
                return widget
            end
            function dofile() return {prepare=function() return true end} end
            io.open=function(path)
                opened_path=path
                if image_present then return {close=function() end} end
            end
            G_reader_settings={saveSetting=function(_,k,v) saved[k]=v end}
        ''')
        source = Path(__file__).resolve().parents[1] / 'kindle/kindledesk.koplugin/main.lua'
        self.plugin = self.lua.execute(source.read_text(encoding='utf-8'))

    def test_sleep_configures_image_and_requests_real_suspend(self):
        self.assertTrue(self.plugin.Dashboard.sleep(self.lua.table()))
        self.assertEqual(self.lua.globals().suspended, 1)
        settings = self.lua.globals().saved
        self.assertEqual(settings.screensaver_type, 'random_image')
        self.assertEqual(settings.screensaver_dir, '/mnt/us/kindle-desk/sleep-screen')
        self.assertFalse(settings.screensaver_show_message)
        self.assertTrue(settings.screensaver_images_crop_to_fit)
        self.assertTrue(settings.screensaver_rotate_auto_for_best_fit)
        self.assertEqual(settings.screensaver_delay, 'disable')

    def test_missing_image_does_not_change_settings_or_sleep(self):
        self.lua.globals().image_present = False
        self.assertFalse(self.plugin.Dashboard.sleep(self.lua.table()))
        self.assertEqual(self.lua.globals().suspended, 0)
        self.assertEqual(list(self.lua.globals().saved), [])

    def test_unsupported_device_does_not_change_settings_or_sleep(self):
        self.lua.globals().supported = False
        self.assertFalse(self.plugin.Dashboard.sleep(self.lua.table()))
        self.assertEqual(self.lua.globals().suspended, 0)
        self.assertEqual(list(self.lua.globals().saved), [])

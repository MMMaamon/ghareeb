"""Offline checks for the opt-in desktop launchers. No socket is opened."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


SOURCE = Path(__file__).resolve().parent


class LauncherTest(unittest.TestCase):
    def test_windows_paths_and_explicit_python(self):
        data = (SOURCE / 'Pair.cmd').read_bytes()
        self.assertNotIn(b'\n', data.replace(b'\r\n', b''))
        script = data.decode('ascii')
        self.assertIn('DisableDelayedExpansion', script)
        for interpreter in ('py.exe -3', 'python.exe'):
            self.assertIn(interpreter + ' -I -B -S "%~dp0live_pair.py"', script)
        self.assertIn('if not exist "%~dp0web\\main.dart.js" goto missing', script)
        self.assertNotIn('YES', script)
        self.assertNotIn('start.py', script)

    @unittest.skipUnless(shutil.which('sh'), 'POSIX shell unavailable')
    def test_mac_syntax(self):
        subprocess.run(['sh', '-n', str(SOURCE / 'Pair.command')], check=True)

    @unittest.skipUnless(os.name == 'posix' and shutil.which('sh'), 'POSIX shell unavailable')
    def test_paths_spaces_missing_files_and_refusal(self):
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            folder = base / 'Ghareeb & Friends (2)'
            folder.mkdir()
            launcher = folder / 'Pair.command'
            shutil.copyfile(SOURCE / launcher.name, launcher)
            # Restrict PATH to test the no-runtime message without triggering
            # an OS installer or picking a different system-wide interpreter.
            (base / 'dirname').symlink_to(shutil.which('dirname'))
            env = dict(os.environ, PATH=str(base))
            shell = shutil.which('sh')

            def run(answer=''):
                return subprocess.run([shell, str(launcher)], cwd=base, input=answer,
                                      capture_output=True, env=env, text=True, timeout=8)

            missing = run()
            self.assertNotEqual(missing.returncode, 0)
            self.assertIn('Extract', missing.stderr)
            (folder / 'web').mkdir()
            for asset in ('index.html', 'main.dart.js'):
                (folder / 'web' / asset).touch()
            shutil.copyfile(SOURCE / 'live_pair.py', folder / 'live_pair.py')
            unavailable = run()
            self.assertNotEqual(unavailable.returncode, 0)
            self.assertIn('Python 3.9', unavailable.stderr)

            (base / 'python3').symlink_to(sys.executable)
            refused = run('192.168.1.10\nNO\n')
            self.assertEqual(refused.returncode, 0, refused.stderr)
            self.assertIn('Type YES', refused.stdout)
            self.assertNotIn('http://', refused.stdout)
            self.assertFalse((folder / '__pycache__').exists())
            invalid = run('0.0.0.0\n')
            self.assertNotEqual(invalid.returncode, 0)
            self.assertNotIn('Type YES', invalid.stdout)


if __name__ == '__main__':
    unittest.main()

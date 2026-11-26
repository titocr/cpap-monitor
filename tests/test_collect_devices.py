import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch
from types import SimpleNamespace
import subprocess
import tempfile

spec = importlib.util.spec_from_file_location('collector', Path(__file__).resolve().parents[1] / 'scripts/collect_devices.py')
collector = importlib.util.module_from_spec(spec)
spec.loader.exec_module(collector)

class CollectorTests(unittest.TestCase):
    def test_card_alias_and_timestamp(self):
        parser = collector.Listing()
        parser.feed('<pre>2000- 1-02 6: 0: 4 114KB <a href="download?file=20000~01.EDF"> 20000101_230000_PLD.edf</a>\n2000- 1-02 6: 1: 4 &lt;DIR&gt; <a href="dir?dir=A:%5CDATALOG"> DATALOG</a></pre>')
        self.assertEqual(parser.links[0], ('download?file=20000~01.EDF', '20000101_230000_PLD.edf', '2000- 1-02 6: 0: 4 114KB'))
        self.assertIn('6: 1: 4', parser.links[1][2])
    def test_edf_truncation_and_html(self):
        data = bytearray(b' ' * 512)
        data[:8] = b'0       '
        data[184:192] = b'512     '
        data[236:244] = b'2       '
        data[252:256] = b'1   '
        data[472:480] = b'3       '
        data.extend(b'\0' * 12)
        collector.validate('test.edf', bytes(data))
        for invalid in (bytes(data[:-1]), bytes(data[:-6]), b'<!DOCTYPE html><html>Error</html>'):
            with self.assertRaises(ValueError):
                collector.validate('test.edf', invalid)
    def test_default_collection_leaves_wifi_and_ring_alone(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            argv = ['collector', '--card-dir', str(root / 'card'), '--state-dir', str(root / 'state')]
            with (
                patch.object(collector.os, 'umask'),
                patch('sys.argv', argv),
                patch('builtins.print'),
                patch.object(collector, 'collect_card', return_value={'status': 'ok'}) as card,
                patch.object(collector, 'ensure_card_wifi') as wifi,
                patch.object(collector, 'collect_ring') as ring,
            ):
                collector.main()
            card.assert_called_once()
            wifi.assert_not_called()
            ring.assert_not_called()

    def ring_args(self, directory, sync=False):
        state_dir = Path(directory)
        (state_dir / 'bin').mkdir()
        for name in ('o2ring-info', 'o2ring-download'):
            (state_dir / 'bin' / name).touch()
        return SimpleNamespace(
            state_dir=state_dir, ring='Synthetic ring', ring_serial='TEST-SERIAL',
            sync_ring_clock=sync,
        )

    def test_sync_deferred_while_recording(self):
        with tempfile.TemporaryDirectory() as directory:
            args = self.ring_args(directory, sync=True)
            result = subprocess.CompletedProcess([], 1, '', 'The ring is not in standby; refusing to set the clock during a recording.')
            with patch.object(collector.subprocess, 'run', return_value=result) as run:
                self.assertEqual(collector.collect_ring(args, {}), {'status': 'recording', 'clock': 'deferred', 'downloaded': 0})
                run.assert_called_once()
                self.assertEqual(run.call_args.args[0][-2:], ['--sync-time', 'TEST-SERIAL'])

    def test_only_discovery_timeout_is_unavailable(self):
        with tempfile.TemporaryDirectory() as directory:
            args = self.ring_args(directory)
            results = [
                subprocess.CompletedProcess([], 3, '', 'Timed out waiting for advertisement'),
                subprocess.CompletedProcess([], 1, '', 'Timed out during communication'),
            ]
            with patch.object(collector.subprocess, 'run', side_effect=results) as run:
                self.assertEqual(collector.collect_ring(args, {})['status'], 'unavailable')
                self.assertEqual(run.call_args.args[0], [str(args.state_dir / 'bin/o2ring-info'), args.ring])
                with self.assertRaises(RuntimeError):
                    collector.collect_ring(args, {})

    def test_interrupted_ring_transfer_preserves_old_file_and_retries(self):
        with tempfile.TemporaryDirectory() as directory:
            args = self.ring_args(directory)
            session = '20000101000000'
            output = args.state_dir / 'o2ring' / (session + '.vld')
            output.parent.mkdir()
            partial = b'\x03\x00' + b'\0' * 24
            complete = partial + b'\0' * 5
            output.write_bytes(partial)
            state = {}

            def run(command, **kwargs):
                if command[0].endswith('o2ring-info'):
                    return subprocess.CompletedProcess(command, 0, f'    {session}\n', '')
                staging = Path(command[-1])
                self.assertNotEqual(staging, output)
                staging.write_bytes(complete if transfer_succeeds else partial)
                return subprocess.CompletedProcess(command, 0 if transfer_succeeds else 1)

            with patch.object(collector.subprocess, 'run', side_effect=run) as mocked:
                transfer_succeeds = False
                with self.assertRaises(RuntimeError):
                    collector.collect_ring(args, state)
                self.assertEqual(output.read_bytes(), partial)
                self.assertEqual(state['ring_sha256'], {})
                self.assertEqual(list(output.parent.iterdir()), [output])

                transfer_succeeds = True
                self.assertEqual(collector.collect_ring(args, state)['downloaded'], 1)
                self.assertEqual(output.read_bytes(), complete)
                revisions = list((args.state_dir / 'revisions/o2ring').iterdir())
                self.assertEqual([path.read_bytes() for path in revisions], [partial])
                self.assertEqual(collector.collect_ring(args, state)['downloaded'], 0)
                self.assertEqual(mocked.call_count, 5)

    def test_json_errors(self):
        collector.validate('Identification.json', b'{"valid":true}')
        with self.assertRaises(ValueError):
            collector.validate('Identification.json', b'{"truncated":')

if __name__ == '__main__':
    unittest.main()

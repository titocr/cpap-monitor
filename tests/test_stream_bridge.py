"""Pure in-memory transport tests: no listener, socket, Docker or patient data."""

import importlib.machinery
import importlib.util
from pathlib import Path
import socket
import unittest
from unittest.mock import MagicMock, Mock, patch

path = Path(__file__).resolve().parents[1] / "container" / "cpap-stream-bridge"
loader = importlib.machinery.SourceFileLoader("bridge", str(path))
spec = importlib.util.spec_from_loader(loader.name, loader)
bridge = importlib.util.module_from_spec(spec)
loader.exec_module(bridge)


class FakeIO:
    def __init__(self, request=b"", response=b"", *, write_size=8192,
                 response_after_shutdown=True, stdin_eof=True, peer_eof=True,
                 blocked_peer_ticks=0, blocked_output_ticks=0):
        self.request = bytearray(request)
        self.response = bytearray(response)
        self.sent = bytearray()
        self.output = bytearray()
        self.write_size = write_size
        self.response_after_shutdown = response_after_shutdown
        self.stdin_eof = stdin_eof
        self.peer_eof = peer_eof
        self.blocked_peer_ticks = blocked_peer_ticks
        self.blocked_output_ticks = blocked_output_ticks
        self.shutdown_at = None
        self.now = 0.0
        self.ticks = 0
        self.max_to_peer = 0
        self.max_to_output = 0
        self.max_peer_buffer = 0
        self.max_output_buffer = 0
        self.request_read = 0
        self.response_read = 0

    def wait(self, readers, writers, timeout):
        self.ticks += 1
        assert self.ticks < 100000, "test loop stalled"
        ready_r = set()
        ready_w = set()
        if "stdin" in readers and (self.request or self.stdin_eof):
            ready_r.add("stdin")
        if "peer" in readers and (not self.response_after_shutdown or self.shutdown_at is not None):
            if self.response or self.peer_eof:
                ready_r.add("peer")
        if "peer" in writers and self.ticks > self.blocked_peer_ticks:
            ready_w.add("peer")
        if "stdout" in writers and self.ticks > self.blocked_output_ticks:
            ready_w.add("stdout")
        self.now += min(timeout, .001 if ready_r or ready_w else 1.0)
        return ready_r, ready_w

    def read_stdin(self, size):
        data = bytes(self.request[:size])
        del self.request[:size]
        self.request_read += len(data)
        self.max_peer_buffer = max(self.max_peer_buffer, self.request_read - len(self.sent))
        return data

    def recv(self, size):
        data = bytes(self.response[:size])
        del self.response[:size]
        self.response_read += len(data)
        self.max_output_buffer = max(self.max_output_buffer, self.response_read - len(self.output))
        return data

    def send(self, data):
        self.max_to_peer = max(self.max_to_peer, len(data))
        size = min(self.write_size, len(data))
        self.sent.extend(data[:size])
        return size

    def write_stdout(self, data):
        self.max_to_output = max(self.max_to_output, len(data))
        size = min(self.write_size, len(data))
        self.output.extend(data[:size])
        return size

    def shutdown_write(self):
        assert self.shutdown_at is None
        self.shutdown_at = (self.now, bytes(self.sent))

    def run(self):
        bridge.pump(self, 0.0, lambda: self.now)


class StreamBridgeTests(unittest.TestCase):
    def test_binary_partial_writes_and_half_close(self):
        data = bytes(range(256)) * 2000
        io = FakeIO(data, data[::-1], write_size=137)
        io.run()
        self.assertEqual(io.sent, data)
        self.assertEqual(io.output, data[::-1])
        self.assertEqual(io.shutdown_at[1], data)

    def test_backpressure_both_directions(self):
        data = b"x" * (bridge.BUFFER_LIMIT * 4)
        io = FakeIO(data, data, write_size=1000, response_after_shutdown=False,
                    peer_eof=False, blocked_peer_ticks=20, blocked_output_ticks=20)
        # Continuous socket eventually hits the explicit EOF-drain bound.
        with self.assertRaises(bridge.Deadline):
            io.run()
        self.assertEqual(io.sent, data)
        self.assertEqual(io.output, data)
        self.assertLessEqual(io.max_peer_buffer, bridge.BUFFER_LIMIT)
        self.assertLessEqual(io.max_output_buffer, bridge.BUFFER_LIMIT)

    def test_empty_input_still_receives_response(self):
        io = FakeIO(b"", b"HTTP/1.1 200 OK\r\n\r\n")
        io.run()
        self.assertEqual(io.output, b"HTTP/1.1 200 OK\r\n\r\n")
        self.assertIsNotNone(io.shutdown_at)

    def test_backend_eof_flushes_output(self):
        io = FakeIO(b"", b"response", write_size=1,
                    stdin_eof=False, response_after_shutdown=False)
        io.run()
        self.assertEqual(io.output, b"response")

    def test_queued_input_truncation_is_failure(self):
        io = FakeIO(b"request", b"", response_after_shutdown=False,
                    blocked_peer_ticks=100)
        with self.assertRaises(bridge.Truncated):
            io.run()

    def test_broken_output_is_failure(self):
        io = FakeIO(b"", b"response")
        io.write_stdout = Mock(side_effect=BrokenPipeError)
        with self.assertRaises(BrokenPipeError):
            io.run()

    def test_connection_reset_is_failure(self):
        io = FakeIO(b"request")
        io.send = Mock(side_effect=ConnectionResetError)
        with self.assertRaises(ConnectionResetError):
            io.run()

    def test_transient_nonblocking_errors_retry_without_losing_bytes(self):
        io = FakeIO(b"request", b"response", write_size=2)
        real_send = io.send
        effects = [BlockingIOError(), InterruptedError()]

        def send(data):
            if effects:
                raise effects.pop()
            return real_send(data)

        io.send = send
        io.run()
        self.assertEqual(io.sent, b"request")
        self.assertEqual(io.output, b"response")

    def test_stalled_peer_after_stdin_eof_has_ten_second_bound(self):
        io = FakeIO(peer_eof=False)
        with self.assertRaises(bridge.Deadline):
            io.run()
        self.assertLessEqual(io.now, 10.01)

    def test_open_stdin_no_peer_data_has_hard_lifetime(self):
        io = FakeIO(stdin_eof=False, peer_eof=False)
        with self.assertRaises(bridge.Deadline):
            io.run()
        self.assertEqual(io.now, 960.0)

    def test_output_backpressure_cannot_extend_drain_deadline(self):
        io = FakeIO(response=b"reply", blocked_output_ticks=10000)
        with self.assertRaises(bridge.Deadline):
            io.run()
        self.assertLessEqual(io.now, 10.01)

    def test_fixed_ipv4_destination_and_connect_timeout(self):
        peer = Mock()
        with patch.object(bridge.socket, "socket", return_value=peer) as factory:
            self.assertIs(bridge.connect_peer(), peer)
        factory.assert_called_once_with(socket.AF_INET, socket.SOCK_STREAM)
        peer.connect.assert_called_once_with(("127.0.0.1", 3000))
        peer.settimeout.assert_called_once_with(10.0)

    def test_connect_failure_closes_socket(self):
        peer = Mock()
        peer.connect.side_effect = TimeoutError()
        with patch.object(bridge.socket, "socket", return_value=peer):
            with self.assertRaises(TimeoutError):
                bridge.connect_peer()
        peer.close.assert_called_once()

    def test_arguments_rejected_before_connect(self):
        with patch.object(bridge.sys, "argv", ["bridge", "other-target"]), \
             patch.object(bridge, "connect_peer") as connect:
            self.assertEqual(bridge.main(), 2)
        connect.assert_not_called()

    def test_error_output_is_fixed_small_and_never_stdout(self):
        with patch.object(bridge.sys, "argv", ["bridge"]), \
             patch.object(bridge, "connect_peer", side_effect=OSError("private details")), \
             patch.object(bridge.os, "write") as write:
            self.assertEqual(bridge.main(), 3)
        write.assert_called_once_with(2, b"cpap-stream-bridge: connection failed\n")

    def test_closed_stderr_preserves_failure_exit(self):
        with patch.object(bridge.sys, "argv", ["bridge"]), \
             patch.object(bridge, "connect_peer", side_effect=OSError()), \
             patch.object(bridge.os, "write", side_effect=BrokenPipeError()):
            self.assertEqual(bridge.main(), 3)

    def test_main_closes_peer_and_adapter_on_each_exit(self):
        for error, code in [(None, 0), (bridge.Deadline(), 4),
                            (OSError(), 5), (bridge.Truncated(), 6)]:
            with self.subTest(code=code):
                peer = MagicMock()
                adapter = MagicMock()
                with patch.object(bridge.sys, "argv", ["bridge"]), \
                     patch.object(bridge, "connect_peer", return_value=peer), \
                     patch.object(bridge, "PipeIO", return_value=adapter), \
                     patch.object(bridge, "pump", side_effect=error), \
                     patch.object(bridge.os, "write"):
                    self.assertEqual(bridge.main(), code)
                peer.__exit__.assert_called_once()
                adapter.__exit__.assert_called_once()

    def test_zero_write_fails_without_spin(self):
        io = FakeIO(b"request")
        io.send = Mock(return_value=0)
        with self.assertRaises(OSError):
            io.run()
        io.send.assert_called_once()

    def test_pipe_flags_restored_on_exit(self):
        peer = Mock()
        peer.fileno.return_value = 5
        with patch.object(bridge.os, "get_blocking", return_value=True), \
             patch.object(bridge.os, "set_blocking") as flags:
            with bridge.PipeIO(peer):
                pass
        self.assertEqual(flags.call_args_list[-2:], [((0, True),), ((1, True),)])


if __name__ == "__main__":
    unittest.main()

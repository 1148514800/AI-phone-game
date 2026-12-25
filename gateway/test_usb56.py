"""No paid traffic. The only allowed upstream is a temporary loopback stub."""
import asyncio
import ssl
import tempfile
import time
import unittest
from pathlib import Path

import httpx

from gateway.usb56 import bridge, credentials


class USBTests(unittest.IsolatedAsyncioTestCase):
    async def test_auth_budget_and_expiry(self):
        seen = []

        async def accept(reader, writer):
            headers = await reader.readuntil(b"\r\n\r\n")
            seen.append(headers)
            writer.write(b"HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\n{}")
            await writer.drain()
            writer.close()

        async with await asyncio.start_server(accept, "127.0.0.1", 0) as server:
            port = server.sockets[0].getsockname()[1]
            app = bridge(port, "local-only", "session-only", 1, time.monotonic()+30)
            async with httpx.AsyncClient(transport=httpx.ASGITransport(app=app),
                                         base_url="https://localhost") as c:
                self.assertEqual((await c.get("/v1/status")).status_code, 401)
                c.headers["Authorization"] = "Bearer session-only"
                self.assertEqual((await c.post("/arbitrary")).status_code, 404)
                self.assertEqual((await c.post("/v1/plan", content=b"a"*65537)).status_code, 413)
                self.assertEqual((await c.get("/v1/status")).status_code, 200)
                self.assertEqual((await c.post("/v1/plan")).status_code, 200)
                self.assertEqual((await c.post("/v1/plan")).status_code, 429)
            self.assertEqual(len(seen), 2)
            for header in seen:
                self.assertIn(b"Bearer local-only", header)
                self.assertNotIn(b"session-only", header)
            expired = bridge(port, "local-only", "session-only", 1, time.monotonic()-1)
            async with httpx.AsyncClient(transport=httpx.ASGITransport(app=expired),
                                         base_url="https://localhost") as c:
                self.assertEqual((await c.get("/v1/status", headers={
                    "Authorization": "Bearer session-only"})).status_code, 401)
            self.assertEqual(len(seen), 2)

    def test_scoped_certificate(self):
        with tempfile.TemporaryDirectory() as folder:
            p = Path(folder)
            encoded = credentials(p)
            self.assertFalse((p/"root.key").exists())
            self.assertLess(len(encoded), 1600)
            self.assertIn("localhost", str(ssl._ssl._test_decode_cert(str(p/"server.pem"))["subjectAltName"]))
            self.assertNotIn("PRIVATE KEY", (p/"ca.pem").read_text())

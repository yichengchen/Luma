"""Range relay. Only the provider can supply an upstream URL."""
import asyncio
import re
import secrets
import time
from dataclasses import dataclass
from urllib.parse import urlsplit
from aiohttp import ClientError, ClientTimeout, web
from yarl import URL

TYPES = {"mpeg":("mp3","audio/mpeg"), "mp3":("mp3","audio/mpeg"),
         "flac":("flac","audio/flac"), "m4a":("m4a","audio/mp4"),
         "aac":("aac","audio/aac"), "wav":("wav","audio/wav")}

@dataclass(frozen=True)
class Source:
    url: str
    codec: str
    duration: int
    lifetime: int

class Relay:
    def __init__(self, session):
        self.session = session
        self.tickets = {}

    def issue(self, request, source):
        if urlsplit(source.url).scheme not in ("http","https") or source.codec not in TYPES:
            raise web.HTTPUnsupportedMediaType()
        now = time.monotonic()
        self.tickets = {k:v for k,v in self.tickets.items() if v[0] > now}
        if len(self.tickets) >= 512:
            raise web.HTTPTooManyRequests()
        suffix, mime = TYPES[source.codec]
        path = f"/luma/stream/{secrets.token_urlsafe(32)}.{suffix}"
        ttl = min(900, max(1, int(source.lifetime)))
        self.tickets[path] = (now+ttl, request.remote, source.url, mime)
        return web.json_response(dict(path=path, duration=source.duration, format=suffix,
                                      expires_in=ttl), headers={"Cache-Control":"no-store"})

    async def audio(self, request):
        if request.method not in ("GET","HEAD"):
            raise web.HTTPMethodNotAllowed(request.method,["GET","HEAD"])
        entry = self.tickets.get(request.path)
        if not entry or entry[0] <= time.monotonic() or request.remote != entry[1]:
            raise web.HTTPNotFound()
        _, _, url, mime = entry
        headers = {"Accept-Encoding":"identity"}
        if r := request.headers.get("Range"):
            if not re.fullmatch(r"bytes=(?:\d{1,18}-\d{0,18}|-\d{1,18})",r):
                raise web.HTTPRequestRangeNotSatisfiable()
            headers["Range"] = r
        response = None
        try:
            async with self.session.request(request.method, URL(url, encoded=True),
                    headers=headers, allow_redirects=True, auto_decompress=False,
                    timeout=ClientTimeout(total=None, sock_connect=10, sock_read=35)) as upstream:
                if upstream.status not in (200,206,416):
                    raise web.HTTPBadGateway()
                out = {h:upstream.headers[h] for h in
                       ("Content-Length","Content-Range","Accept-Ranges","Last-Modified","ETag")
                       if h in upstream.headers}
                out.update({"Content-Type":mime,"Cache-Control":"private, no-store"})
                response = web.StreamResponse(status=upstream.status, headers=out)
                await response.prepare(request)
                if request.method != "HEAD":
                    async for chunk in upstream.content.iter_chunked(65536):
                        await response.write(chunk)
                await response.write_eof()
                return response
        except (ClientError, TimeoutError, OSError):
            if response is not None and response.prepared:
                response.force_close()
                if request.transport:
                    request.transport.close()
                return response
            raise web.HTTPBadGateway() from None

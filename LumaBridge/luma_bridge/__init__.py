"""Luma Bridge for Music Assistant 2.11.3. No player registration."""
import asyncio
import re
from aiohttp import web
from music_assistant_models.media_items.metadata import IMAGE_PROXY_ID_RESOLVER
from music_assistant.helpers.json import json_dumps
from music_assistant_models.auth import Scope
from music_assistant_models.enums import MediaType, StreamType
from music_assistant.models.plugin import PluginProvider
from music_assistant.helpers.provider_access import visible_playback_sources
from music_assistant.controllers.webserver.helpers.auth_middleware import (
    get_authenticated_user, has_scope, set_current_user, set_current_token,
)
from .relay import Relay, Source

async def setup(mass, manifest, config):
    return Bridge(mass, manifest, config, set())

class Bridge(PluginProvider):
    async def handle_async_init(self):
        self.relay = Relay(self.mass.http_session)
        route = self.mass.webserver.register_dynamic_route
        self.remove_routes = []
        try:
            for path, handler in [
                ("/luma/stream/info", self.info),
                ("/luma/lyrics", self.info),
                ("/luma/radar", self.info),
                ("/luma/guess", self.info),
                ("/luma/stream/*", self.relay.audio),
            ]:
                self.remove_routes.append(route(path, handler))
        except Exception:
            await self.unload()
            raise

    async def unload(self, is_removed=False):
        for remove in self.remove_routes:
            remove()
        self.remove_routes.clear()
        self.relay.tickets.clear()

    async def info(self, req):
        if req.method != "POST":
            raise web.HTTPMethodNotAllowed(req.method, ["POST"])
        auth = req.headers.get("Authorization", "")
        if not auth.startswith("Bearer "):
            raise web.HTTPUnauthorized()
        user = await get_authenticated_user(req)
        if not user:
            raise web.HTTPUnauthorized()
        if not all(has_scope(user, s) for s in (Scope.LIBRARY_READ, Scope.PLAYERS_CONTROL)):
            raise web.HTTPForbidden()
        set_current_user(user)
        set_current_token(auth[7:])
        try:
            body = await req.json()
            if not isinstance(body, dict):
                raise web.HTTPBadRequest()
        except (KeyError, ValueError, TypeError):
            raise web.HTTPBadRequest() from None
        allowed = visible_playback_sources(self.mass, user)
        providers = {p.instance_id:p for p in self.mass.get_providers_for_user(user)
                     if p.domain == "qqmusic" and p.available
                     and (allowed is None or p.instance_id in allowed)}
        if req.path in ("/luma/radar", "/luma/guess"):
            instance = body.get("provider")
            page = body.get("page")
            if not isinstance(instance, str) or type(page) is not int or not 1 <= page <= 2147483647:
                raise web.HTTPBadRequest()
            if instance not in providers:
                raise web.HTTPForbidden()
            return await recommendations(self, providers[instance], user, req.path, page)
        uri = body.get("uri")
        if not isinstance(uri, str) or not re.fullmatch(
            r"(?:library|qqmusic(?:--[\w-]+)?)://track/[A-Za-z0-9_-]{1,128}", uri
        ):
            raise web.HTTPBadRequest()
        domain = uri.split(":")[0]
        if not providers or (domain not in ("library", "qqmusic") and domain not in providers):
            raise web.HTTPForbidden()
        if domain == "qqmusic":
            uri = uri.replace("qqmusic:", next(iter(providers))+":", 1)
        try:
            track = await self.mass.music.get_item_by_uri(uri)
            if track.media_type != MediaType.TRACK:
                raise web.HTTPNotFound()
            if not user.allow_explicit and track.metadata.explicit:
                raise web.HTTPForbidden()
            mappings = sorted((m for m in track.provider_mappings
                               if m.available and m.provider_instance in providers),
                              key=lambda m: m.provider_instance != domain)
            if not mappings:
                raise web.HTTPNotFound(text="No accessible QQ Music source")
            m = mappings[0]
            provider = providers[m.provider_instance]
            if req.path == "/luma/lyrics":
                # The QQ integration in MA 2.11.3 normalizes QRC to LRC.
                # Use that same authorized instance and its existing session.
                try:
                    async with asyncio.timeout(4):
                        reply = await provider._run_with_session(
                            provider._qq_lyric.get_lyric(m.item_id, qrc=True, trans=False)
                        )
                    text = (reply.lyric or "").strip()
                except Exception:
                    # API changes, network errors or missing data must not block playback.
                    text = ""
                if len(text) > 512000 or not re.search(r"\(\d+,\d+\)", text):
                    text = ""
                return web.json_response({"qrc": text}, headers={"Cache-Control": "no-store"})
            detail = await provider.get_stream_details(m.item_id, MediaType.TRACK)
            if detail.stream_type != StreamType.HTTP or not detail.path:
                raise web.HTTPUnsupportedMediaType()
            if (detail.data or {}).get("preview"):
                raise web.HTTPForbidden(text="Preview only")
            source = Source(detail.path, detail.audio_format.content_type.value,
                            track.duration or 0, detail.expiration or 600)
            return self.relay.issue(req, source)
        except web.HTTPException:
            raise
        except Exception as exc:
            self.logger.warning("Luma resolve failed (%s)", type(exc).__name__)
            raise web.HTTPBadGateway(text="Music source unavailable") from None

async def recommendations(bridge, provider, user, path, page):
    """Use the selected MA account's QQ session. Guess is a fresh batch, not an offset."""
    try:
        radar = path == "/luma/radar"
        sdk = provider._qq_recommend
        async with asyncio.timeout(10):
            response = await provider._run_with_session(
                sdk.get_radar_recommend(page=page) if radar else sdk.get_guess_recommend()
            )
        tracks = provider._parse_items(provider._parse_track, response.songs)
        items = [t for t in tracks if t.available and (user.allow_explicit or not t.metadata.explicit)]
        resolver = IMAGE_PROXY_ID_RESOLVER.set(bridge.mass.metadata.get_image_proxy_id)
        try:
            return web.json_response(
                {"items": [t.to_dict() for t in items], "page": page,
                 "has_more": response.has_more if radar else bool(response.songs)},
                headers={"Cache-Control": "no-store"}, dumps=json_dumps,
            )
        finally:
            IMAGE_PROXY_ID_RESOLVER.reset(resolver)
    except TimeoutError:
        raise web.HTTPGatewayTimeout() from None
    except Exception as exc:
        bridge.logger.warning("QQ recommendations failed (%s)", type(exc).__name__)
        raise web.HTTPBadGateway(text="Recommendations unavailable") from None

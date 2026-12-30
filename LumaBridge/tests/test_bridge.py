import pytest
from aiohttp import web, ClientSession
from aiohttp.test_utils import TestServer, TestClient
from types import SimpleNamespace as Obj
from unittest.mock import AsyncMock
import luma_bridge as lb
from luma_bridge.relay import Relay

@pytest.mark.asyncio
async def test_player(tmp_path,monkeypatch):
    recording=tmp_path/"test.mp3"
    recording.write_bytes(bytes(range(256))*512)
    async def source(req):
        assert "Authorization" not in req.headers
        return web.FileResponse(recording)
    upstream=web.Application()
    upstream.router.add_get("/file",source)
    async with TestServer(upstream) as origin, ClientSession() as http:
        detail=Obj(stream_type=lb.StreamType.HTTP,path=str(origin.make_url("/file")),
                   audio_format=Obj(content_type=Obj(value="mpeg")),expiration=300,data={})
        provider=Obj(instance_id="qqmusic--abc",domain="qqmusic",available=True,
                     get_stream_details=AsyncMock(return_value=detail))
        track=Obj(media_type=lb.MediaType.TRACK, duration=60,metadata=Obj(explicit=False),
                  provider_mappings=[Obj(item_id="123",available=True,provider_instance=provider.instance_id)])
        bridge=Obj(relay=Relay(http), mass=Obj(music=Obj(get_item_by_uri=AsyncMock(return_value=track)),
                    get_providers_for_user=lambda u:[provider]))
        monkeypatch.setattr(lb,"get_authenticated_user",AsyncMock(return_value=Obj(allow_explicit=True)))
        monkeypatch.setattr(lb,"has_scope",lambda u,s:True)
        monkeypatch.setattr(lb,"visible_playback_sources",lambda m,u:None)
        app=web.Application()
        async def info(r): return await lb.Bridge.info(bridge,r)
        app.router.add_post("/info",info)
        app.router.add_post("/luma/lyrics",info)
        app.router.add_get("/luma/stream/{name}",bridge.relay.audio)
        async with TestClient(TestServer(app)) as client:
            assert (await client.post("/info")).status==401
            async def issue(uri="library://track/1"):
                return await client.post("/info",json=dict(uri=uri),headers={"Authorization":"Bearer test"})
            assert (await issue("https://example.org/")).status==400
            async def lyrics():
                return await client.post("/luma/lyrics", json={"uri":"library://track/1"},
                                         headers={"Authorization":"Bearer test"})
            assert (await client.post("/luma/lyrics")).status == 401
            sample="[0,1000]测(0,500)试(500,500)"
            provider._qq_lyric = Obj(get_lyric=AsyncMock(return_value=Obj(lyric=sample)))
            async def session(coro): return await coro
            provider._run_with_session=session
            result=await lyrics()
            assert (await result.json())["qrc"] == sample
            provider._qq_lyric.get_lyric.assert_awaited_with("123", qrc=True, trans=False)
            provider.get_stream_details.assert_not_awaited()
            provider._qq_lyric.get_lyric.return_value=Obj(lyric="[00:00.00]测试")
            assert not (await (await lyrics()).json())["qrc"]
            provider._qq_lyric.get_lyric.side_effect=TimeoutError()
            assert not (await (await lyrics()).json())["qrc"]
            res=await issue()
            path=(await res.json())["path"]
            assert (await client.head(path)).content_length==recording.stat().st_size
            res=await client.get(path, headers={"Range":"bytes=25-45"})
            assert res.status==206 and await res.read()==bytes(range(25,46))
            assert res.headers["Content-Range"]=="bytes 25-45/131072"
            assert (await client.get(path,headers={"Range":"bytes=900000-"})).status==416
            assert await (await client.get(path)).read()==recording.read_bytes()
            detail.data={"preview":True}
            assert (await issue()).status==403
            monkeypatch.setattr(lb,"visible_playback_sources",lambda m,u:[])
            assert (await issue()).status==403
            assert (await lyrics()).status==403
            bridge.relay.tickets.clear()
            assert (await client.get(path)).status==404

@pytest.mark.asyncio
async def test_recommendations(monkeypatch):
    def song(explicit):
        return Obj(available=True, metadata=Obj(explicit=explicit), to_dict=lambda: {"item_id":"1"})
    reply = Obj(songs=[song(False), song(True)], has_more=False)
    sdk = Obj(get_radar_recommend=AsyncMock(return_value=reply),
              get_guess_recommend=AsyncMock(return_value=reply))
    async def session(coro):
        return await coro
    provider = Obj(instance_id="qqmusic--abc", domain="qqmusic", available=True,
                   _qq_recommend=sdk, _run_with_session=session,
                   _parse_track=None, _parse_items=lambda _,items: items)
    bridge = Obj(mass=Obj(get_providers_for_user=lambda u:[provider],
                          metadata=Obj(get_image_proxy_id=lambda p,x:"image")))
    monkeypatch.setattr(lb,"get_authenticated_user",AsyncMock(return_value=Obj(allow_explicit=False)))
    monkeypatch.setattr(lb,"has_scope",lambda u,s:True)
    monkeypatch.setattr(lb,"visible_playback_sources",lambda m,u:[provider.instance_id])
    app = web.Application()
    async def handler(req):
        return await lb.Bridge.info(bridge,req)
    app.router.add_post("/luma/radar",handler)
    app.router.add_post("/luma/guess",handler)
    async with TestClient(TestServer(app)) as client:
        async def fetch(path="radar", page=2, instance=provider.instance_id):
            return await client.post("/luma/"+path,json={"page":page,"provider":instance},
                                     headers={"Authorization":"Bearer test"})
        assert (await client.post("/luma/radar")).status == 401
        for bad in [True, 0, -1, "1", 1.2]:
            assert (await fetch(page=bad)).status == 400
        assert (await fetch(instance="other")).status == 403
        sdk.get_radar_recommend.assert_not_called()
        res = await fetch()
        assert res.headers["Cache-Control"] == "no-store"
        assert await res.json() == {"page":2,"items":[{"item_id":"1"}],"has_more":False}
        sdk.get_radar_recommend.assert_awaited_once_with(page=2)
        assert (await (await fetch("guess")).json())["has_more"]
        sdk.get_guess_recommend.assert_awaited_once_with()
        sdk.get_radar_recommend.side_effect=TimeoutError()
        assert (await fetch()).status == 504
        monkeypatch.setattr(lb,"visible_playback_sources",lambda m,u:[])
        assert (await fetch()).status == 403

# Luma Bridge

面向 Music Assistant 2.11.3 的本地插件，使用 MA 的现有 Web 服务。当前只解析 QQ 音乐及其音乐库映射。服务器无需额外开放端口，客户端不注册音箱。

## Docker Compose 部署

将 LumaBridge 目录复制到 MA 的 docker-compose.yaml 所在目录。以下命令均在该 Compose 项目根目录运行。compose.luma.yaml 为独立的叠加配置，普通启动不会加载它。验证与启用分开操作。以下适用于现有容器的 Python 3.14 路径及 Compose 项目名。升级镜像后先检查路径。插件使用内部接口，未发布至社区目录。

只校验，不重启

```sh
sudo docker compose -p music-assistant -f docker-compose.yaml -f LumaBridge/compose.luma.yaml config -q
```

在允许中断服务的维护时段，备份 /data，并确认 latest 镜像 ID 与运行中容器相同后才启用。下列命令会重建 MA 服务。随后在 MA 的插件管理里添加 Luma Bridge。

```sh
sudo docker compose -p music-assistant -f docker-compose.yaml -f LumaBridge/compose.luma.yaml up -d --no-deps --pull never music-assistant-server
```

以后重建服务时需继续带上两个 -f 参数。回退时先在 MA 中移除插件配置，再用原始 docker-compose.yaml 单独重建该服务即可。没有修改原始文件。

## 传输与权限

- POST /luma/stream/info 使用 MA Bearer 认证，JSON 参数 uri 只接受 QQ Music 或 library 曲目。要求 library.read 和 players.control。检查音源可见性、播放权限、明确内容标记及试听限制。
- 返回 path、duration、format、expires_in。path 是同一客户端 IP 在有效期内可重复读取的临时地址，不要分享。GET 和 HEAD 透传单段 Range，只有上游支持部分读取时才能精确定位。请求不携带长期凭证。只用于可信内网直连，请勿对公网开放或通过共享 IP 的反向代理暴露。
- 音频按原格式转发，不落盘，不转码。仅已识别格式可用。到期后需重新请求地址。系统不会把试听升级成整曲。
- 客户端用 MA 原生 music/mark_played 写入播放历史。权限不足时不影响播放。
- 本地回归测试需要对应版本 MA 源码及其 Python 依赖、pytest、pytest-asyncio。从本目录运行 python -m pytest tests。测试使用临时 HTTP 上游和模拟的服务端身份，不读取任何真实音频。

## 0.2 歌词接口

POST /luma/lyrics 使用与音频解析相同的 Bearer 认证、音源权限和曲目 URI。使用 MA 2.11.3 已登录的 QQ 音乐插件请求已授权的逐字时间信息。插件的内部接口可能随版本变化。无逐字标记、超时或上游接口不可用时，qrc 为空字符串。LumaTV 此时调用 MA 的 metadata/get_track_lyrics，优先使用同步 LRC。此接口不发放音频地址，不记录歌词或令牌。

## 0.3 推荐接口

POST /luma/radar 和 /luma/guess 沿用音频解析的 Bearer 认证与权限检查。JSON 参数 provider 是当前账号可用的 QQ 音乐实例 ID，page 是从 1 开始的整数。响应包含 items、page 和 has_more。私人雷达使用 QQ 页码和 HasMore。猜你喜欢每次从 QQ 电台获取新一批，page 仅作为客户端批次号，可能出现重复。只请求曲目元数据。

已挂载旧版目录时，替换 luma_bridge/__init__.py 后需要让 MA 进程重新加载 Python 代码。仅重载插件可能继续使用原模块。重启 MA 容器会中断播放器连接。

# Luma

在 Apple TV 上听 QQ 音乐。Luma 连接家里的 Music Assistant，在电视上浏览推荐、搜索音乐、管理播放队列，也能把逐字歌词铺满屏幕。

[客户端使用说明](LumaTV/README.md) · [服务端部署指南](LumaBridge/README.md) · [Xcode 工程](LumaTV/LumaTV.xcodeproj)

## 两个项目如何配合

| 项目 | 运行位置 | 职责 |
| --- | --- | --- |
| [LumaTV](LumaTV/) | Apple TV，tvOS 17 及以上 | 使用 UIKit 构建界面，维护本机队列，通过 AVPlayer 拉流播放 |
| [Luma Bridge](LumaBridge/) | 运行 Music Assistant 的服务器或 NAS | 复用 MA 已登录的 QQ 音乐账号，提供推荐、逐字歌词和音频中转 |

选歌后，LumaTV 向 Bridge 申请临时播放地址。AVPlayer 从这个地址拉取音频，Bridge 按原格式转发，不转码、不保存音频文件。播放和切歌由 Apple TV 控制，无需配置 Sendspin 或其他房间的音箱。

**只装客户端就能登录 MA、浏览音乐库和搜索。** 播放完整歌曲、获取私人雷达、连续加载推荐和获取 QQ 逐字歌词需要启用 Bridge。当前支持 QQ 音乐曲目及关联到 QQ 音乐的库内曲目，整曲播放取决于账号权限。

## 快速开始

1. **准备音源。** 在 Music Assistant 中添加并登录 QQ 音乐，确认电视使用的 MA 账号可以访问该音源。音质偏好也在这里设置，想优先听无损可选择 FLAC。
2. **部署 Bridge。** 按[部署指南](LumaBridge/README.md)将插件目录只读挂载到 MA 容器，再到 MA 的插件管理中添加 **Luma Bridge**。插件沿用 MA 的 Web 服务，无需另开端口。
3. **运行客户端。** 在 Mac 上用 Xcode 打开 [LumaTV.xcodeproj](LumaTV/LumaTV.xcodeproj)，选择 LumaTV 和 Apple TV 模拟器运行。安装到实体 Apple TV 时，需配置开发团队、Bundle ID 和签名。
4. **连接服务器。** 在电视上输入自己的 MA 地址，例如 `http://<NAS-IP>:8095`。使用 MA 用户名和密码登录，或留空用户名，在密码栏填入专用访问令牌。选一首有整曲权限的歌，确认可以播放。

> Bridge 使用 MA 内部接口，当前验证版本为 **Music Assistant 2.11.3**。[Compose 示例](LumaBridge/compose.luma.yaml)中的服务名和 Python 3.14 路径需与实际容器一致。重建或重启 MA 容器会中断播放。请在可信局域网内直连，勿将 Bridge 暴露到公网。

## 在电视上使用

- **连续推荐**　首页的「猜你喜欢」和「私人雷达」分别去重。浏览或播放到最后几首时自动加载下一批，直到音源停止提供新歌。
- **同步歌词**　优先显示 QQ 逐字歌词，缺少逐字时间时回退到逐行歌词。可在标准布局与大屏歌词之间切换。
- **音质显示**　播放页显示当前音源格式，如「无损 FLAC」或「MP3 320K」。MP3 码率由播放器估算。
- **遥控器返回**　在「正在播放」按返回键回到首页，音乐继续播放。若队列或大屏歌词已展开，先逐层收起。

## 开发与测试

仓库包含 Xcode 工程和本地 Swift 包，可直接构建。修改 [project.yml](LumaTV/project.yml) 后，在 `LumaTV/` 下运行 `xcodegen generate` 重新生成工程。

从仓库根目录执行以下命令，可检查推荐分页和音质显示。

```sh
cd LumaTV
swiftc Sources/Media.swift Sources/RecommendationFeed.swift Tests/FeedTests.swift -o /tmp/luma-feed-tests
/tmp/luma-feed-tests
swiftc Sources/Media.swift Tests/QualityTests.swift -o /tmp/luma-quality-tests
/tmp/luma-quality-tests
```

Bridge 的 [Python 测试](LumaBridge/tests/test_bridge.py)使用模拟音源，依赖和运行方式见[服务端说明](LumaBridge/README.md#传输与权限)。

歌词和流体背景使用适配 tvOS 的 [MelismaKit](LumaTV/Vendor/MelismaKit/)，该组件采用 AGPL-3.0-only。详见 [LICENSE](LumaTV/Vendor/MelismaKit/LICENSE) 和 [NOTICE](LumaTV/Vendor/MelismaKit/NOTICE)。

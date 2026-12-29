![VerseDeck 音乐工作室](docs/banner.svg)

[English](README.md) · **简体中文** · [使用指南](docs/guide.zh-CN.md) · [隐私与数据](SECURITY.md) · [参与开发](CONTRIBUTING.md)

# VerseDeck

在 Mac 上做一首中文说唱或流行歌。写几句故事，听听它唱出来是什么样。喜欢旋律，觉得人声太轻？保留这次演唱，单独调混音。只想改一句字幕？改完时间，重新打包就行。

**Apple 芯片 · macOS 14 及以上 · 中英文界面**

安装好模型后，可以离线完成写词、作曲、分轨、混音和导出，无需 API 密钥。

**[下载 VerseDeck 1.0.1 · Apple 芯片版 DMG](https://github.com/gylucio/VerseDeck/releases/download/v1.0.1/VerseDeck-1.0.1-arm64.dmg)** · [更新说明与校验值](https://github.com/gylucio/VerseDeck/releases/tag/v1.0.1)

## 选一种方式做歌

| 一键生成 | 写词 | 作曲 | 需要付费的环节 |
| --- | --- | --- | --- |
| **本地** · 新作品默认 | 本机 Qwen | 本机 ACE-Step | 无 |
| **云端** | DeepSeek Pro | 腾讯云 Mureka 9.5 | 写词按量，作曲按首 |
| **混合** | DeepSeek Pro | 本机 ACE-Step | 仅写词按量 |

三种模式都先给你看歌词。确认后，VerseDeck 保留生成的原唱，在本机分离人声和伴奏、对齐歌词、混音并导出。已有 DeepSeek 方案时，可以直接在确认页换成本地作曲，不用再付一次写词费。

## 做一首 30 秒的小样

### 1. 安装应用

打开 DMG，把 **VerseDeck Community** 拖到「应用程序」。如果已安装旧版，请先退出旧版。打开新版后，在「一键生成」里可以看到本地、云端、混合三个选项。

首次安装模型需要联网，请准备好 [Homebrew](https://brew.sh/)，或提前装好 `uv` 和 `ffmpeg`。本地作曲和从源码构建都需要 Xcode 命令行工具。应用使用本机临时签名，尚未通过 Apple 公证。

<details>
<summary>从 v1.0.1 源码构建</summary>

```sh
git clone --branch v1.0.1 --single-branch https://github.com/gylucio/VerseDeck.git
cd VerseDeck
bash Mac/build.sh
open "dist/VerseDeck Community.app"
```

也可以[下载 1.0.1 源码](https://github.com/gylucio/VerseDeck/releases/download/v1.0.1/VerseDeck-1.0.1-source.zip)，解压后双击 `Build.command`。构建完成后，在访达中打开生成的应用。

</details>

### 2. 安装本地模型

打开「环境与模型」，选「全本地制作」。依次安装「本地写词」「作曲与局部重做」「分轨与歌词对齐」。每项都包含基础环境。保留原唱时可以跳过换声组件。

模型和依赖需要数 GB 磁盘空间。只用云端或混合模式时，可以[按需安装](docs/guide.zh-CN.md#安装哪些组件)。

### 3. 先听副歌

点「新建作品」→「一键生成」，选「本地」「流行」和 `00:30`。歌名可以留空。试试这段素材。

> 楼上练琴，每晚都卡在同一个小节。今天我搬家，纸箱刚封好，他终于弹过去了。写一首安静的中文流行歌。副歌里，我拿起扫帚，没敲天花板催他停，倒是给他打起了拍子。

1. 点「生成创作方案」。先念一遍副歌。如果转折出现得太早，直接把那句挪到最后。
2. 点「确认并生成歌曲」。看到「制作完成」后，点击某一行歌词，就能从那句开始听。
3. 在「我的作品」里找回成品，或下载 MP3、FLAC、WAV 和带同步歌词、离线播放器的 ZIP。

**实际要等多久？** 在一台 16 GB 内存的 Apple 芯片 Mac 上，模型已安装，两次本地流行短歌从确认到打包分别用了 43 秒和 51 秒。目标都是 30 秒，成品分别为 39 秒和 30 秒。时长和歌词位置都可能有偏差，演示前请试听。

## 想自己控制每一步

![专业模式中调整流行歌曲的艺术方向](docs/studio.zh-CN.png)

| 想改什么 | 去哪里改 |
| --- | --- |
| 换个唱法，比较两版副歌 | 在「艺术方向」调整唱法，去「生成与选曲」试听候选，或用 ACE-Step 局部重做 |
| 让人声更靠前 | 在「混音母带」调主唱增益，重新渲染 |
| 歌词跳得太早 | 在「歌词与导出」调整每行起点，重新生成成品包 |
| 找回昨天的版本 | 打开「历史版本」，按时间和制作步骤查找 |

专业模式还支持中英混写、混合最多四种曲风、使用授权录音换声，以及把最多八首作品打包成专辑。详见[使用指南](docs/guide.zh-CN.md)。

## 分享之前

项目和历史版本以明文保存在本机。导入聊天前请先去掉隐私信息。云端和混合模式会把所需素材发给对应服务，具体费用以服务商账单为准。请使用有权处理的材料和录音。发布到音乐平台需要手动操作。

[隐私与数据](SECURITY.md) · [中断后继续制作](docs/guide.zh-CN.md#中断后继续制作) · [第三方声明](NOTICE.md)

VerseDeck 原创代码采用 [MIT](LICENSE) 许可。[Seed-VC 适配补丁](engine/seed.patch) 单独采用 [GPL-3.0](engine/LICENSE-GPL-3.0) 许可。

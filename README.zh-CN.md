![VerseDeck 音乐工作室](docs/banner.svg)

[English](README.md) · **简体中文** · [安装与使用](docs/guide.zh-CN.md) · [隐私说明](SECURITY.md)

# VerseDeck

一款为 Apple 芯片 Mac 设计的中文说唱工作室。从一段聊天或一个故事开始，写词、编曲、试听选曲、录制音色、混音，最后导出带同步歌词的作品。每一步都可以修改，使用时无需打开 ChatGPT 会话。

**0.9.0 预览版** · macOS 14 及以上 · Apple 芯片 · SwiftUI 与 Python 3.11

![使用虚构屋顶花园素材的创作界面](docs/studio.png)

## 快速开始

1. 安装 Xcode 命令行工具，然后下载源码并构建应用。

   ```sh
   git clone https://github.com/gylucio/VerseDeck.git
   cd VerseDeck
   bash Mac/build.sh
   open "dist/VerseDeck Community.app"
   ```

   也可以在 GitHub 点击 **Code → Download ZIP**，解压后双击 **Build.command**。构建完成后，访达会定位到 `dist/` 中的应用。
2. 打开「环境与模型」，选择中文或英文，先安装「基础环境」。请预先安装 [Homebrew](https://brew.sh/)，或自行安装 uv 和 FFmpeg。首次安装需要联网，依赖与模型会占用数 GB 以上空间。
3. 全本地创作再安装「本地写词」「作曲与局部重做」「换声（含分轨）」。本地作曲需要 Apple 开发工具。走云端作曲并保留原唱时，安装基础环境和分轨即可，在「设置 · 艺名与模型」配置服务。
4. 点「新建作品」和「添加虚构聊天」，试试输入“把屋顶种花的聊天写成轻松说唱，让向日葵在副歌里抢拍”。选择偏好，生成或粘贴歌词，再进入「生成与选曲」。第一次建议只试一版短歌。

预览版仅做了本机临时签名，尚未通过 Apple 公证。若系统拦截下载的应用，可审阅源码并在本机构建。工程没有附带模型权重。

## 功能

- 19 位艺人、57 首代表作链接，最多混合 4 种参考。可分别指定写词、押韵、节奏和编曲方向。未附带艺人音频或音色。
- 支持中文、英文和双语互押。本机检查韵脚与重复句，默认单轮，按需改稿。
- 支持 ACE-Step 本地作曲和可选云端生成。局部重做另存为候选，保留原版。
- 分离主唱和伴奏，保留原唱或用授权录音换声。支持逐句回听、校准时间轴和混音检查。
- 导出 WAV、MP3、LRC、歌词及离线播放器。专辑最多 8 首，可选封面。发布需手动完成。

## 分享前

应用会在本机明文保存项目。云端操作会发送相应输入，并可能产生费用。导入聊天或分享成品前，请阅读[数据流向与隐私说明](SECURITY.md)。

[模型配置与架构](docs/guide.zh-CN.md) · [参与贡献](CONTRIBUTING.md)

## 开源许可

原创部分采用 [MIT](LICENSE)。[Seed-VC 适配补丁](engine/seed.patch) 单独采用 [GPL-3.0](engine/LICENSE-GPL-3.0)。详见[第三方声明](NOTICE.md)。

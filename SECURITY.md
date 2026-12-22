# Privacy and security · 隐私与安全

| Action / 操作 | Data / 数据 |
| --- | --- |
| Local edits / 本地创作 | Projects, history, imported text, requests, logs, audio and references are stored under `~/Library/Application Support/VerseDeck Community/`. 项目、历史、请求、录音及临时分轨会保留在本机，未加密。 |
| Setup / 安装 | Homebrew, uv, GitHub and Hugging Face may receive download requests. 安装时会联网获取工具、依赖和模型。模型缓存也可能位于应用目录外。 |
| Keys / 密钥 | Use the in-app settings. Keys use macOS Keychain. 验证密钥会联系对应服务。请勿把密钥填入歌词、提示、文件或问题报告。 |
| Usage / 用量 | Generation records include timestamp, model, masked key, status, available counts and estimates. 本机 Usage 目录保留脱敏密钥首尾、调用状态、用量及估价。删除钥匙串密钥不会清除此记录。 |
| Cloud writing / 云端写词 | The chosen service receives the relevant material, chat, comments, instructions and draft. Remove names and identifiers first. 云端构思、写词、修改和审核会发送相关文本，请先脱敏。 |
| Cloud music / 云端作曲 | Sends lyrics and production parameters. Voice conversion uses local audio. 云端作曲发送歌词和生成要求，本人参考录音用于本机换声。 |
| Sharing / 分享 | ZIP includes credits, audio, original mix, backing, lyrics, player and optional art. 成品可能包含可识别音色、署名和歌词，发布前请逐项检查。外部链接会打开第三方网站。 |

Use voices and source material only with permission. Versions can retain earlier text after editing. Deleting the app leaves projects and keys intact. Remove stored keys from Settings first. Quit the app and back up wanted files before removing its data. Do not share the project directory, screenshots with account details, or full logs.

仅使用获得授权的声音和素材。修改后旧版本仍可能保留原文。卸载应用不会清除项目或钥匙串。需要清理时先在设置删除密钥，退出应用并备份所需文件，再处理本机项目目录。不要公开项目目录、含账号信息的截图或完整日志。

Report sensitive issues privately to the maintainer. If a credential is exposed, revoke it at the provider. 请私下联系维护者报告敏感问题，泄露的密钥应在服务商处立即撤销。

Treat the local Recovery directory as private. An unfinished job may retain a receipt, a provider response with a temporary download link and audio until recovery succeeds or you discard it. Exclude it from issue reports.

本地 Recovery 目录可能暂存请求凭据、包含临时下载链接的服务商响应以及音频。恢复成功或手动放弃后清除。请勿将该目录附在问题报告中。

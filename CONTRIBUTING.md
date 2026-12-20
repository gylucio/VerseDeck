# Development · 开发

Build on Apple silicon with Xcode command line tools. 在 Apple 芯片的 Mac 上安装 Xcode 命令行工具后执行以下命令。

```sh
bash Mac/build.sh
python3 scripts/privacy.py --app
uv run --no-project --python 3.11 --with numpy --with pillow python -B tests/smoke.py
```

The smoke test needs FFmpeg. It uses generated signals and never calls music or writing services. Run `bash scripts/package.sh` for local DMG and source ZIP builds. Packaging never publishes anything. Inspect both artifacts and the Git diff before release. Automated checks cannot certify privacy.

冒烟测试需要 FFmpeg，只用合成信号，不调用写词或音乐服务。运行 `bash scripts/package.sh` 在本机生成 DMG、源码 ZIP 与校验值。打包不会上传文件。发布前请人工核对 Git 差异和两个成品，自动检查无法代替隐私审查。

Use fictional fixtures. Review new paths in both `.gitignore` and `scripts/privacy.py`. Keep provider keys, user content, generated tracks, model files and debug output outside the repository. Use private reporting for sensitive issues.

只用虚构数据测试。新增文件需同时检查忽略规则和打包白名单。禁止加入密钥、真实用户内容、歌曲、权重和调试输出。敏感问题请私下反馈。

# Licensing and third-party notices · 许可与第三方声明

Original VerseDeck code, artwork and documentation are licensed under the [MIT License](LICENSE). The following exception applies to the Seed-VC adaptation.

VerseDeck 原创代码、美术和文档采用 [MIT 许可证](LICENSE)。Seed-VC 适配补丁单独授权。

## Seed-VC

- [engine/seed.patch](engine/seed.patch) is distributed under [GNU GPL version 3](engine/LICENSE-GPL-3.0) (SPDX: GPL-3.0-only). It is excluded from the MIT grant.
- Upstream source: [Plachtaa/seed-vc, inference.py at 51383ef](https://github.com/Plachtaa/seed-vc/blob/51383efd921027683c89e5348211d93ff12ac2a8/inference.py). Upstream portions remain copyright their respective authors.
- Changes by VerseDeck contributors, 2026: convert pitch arrays to float32 and process BigVGAN audio in overlapping windows on Metal. The installer applies the patch to a separate script.
- `engine/seed.patch` 采用 GNU GPL 第 3 版，不适用本项目的 MIT 授权。该补丁调整音高数组精度，并在 Metal 上对 BigVGAN 分段处理。安装时根据上述固定版本生成独立脚本。

## Dependencies · 其他依赖

The app installs external components separately. Check the terms of each component, model and service before use or redistribution. Model weights are not included.

外部依赖按需安装。第三方代码、模型权重与云服务分别适用各自的条款。工程未附带模型权重。

- [ACE-Step C++](https://github.com/ServeurpersoCom/acestep.cpp) · [GGUF weights](https://huggingface.co/Serveurperso/ACE-Step-1.5-GGUF)
- [Demucs](https://github.com/adefossez/demucs) · [MLX examples](https://github.com/ml-explore/mlx-examples) · [Qwen](https://huggingface.co/mlx-community/Qwen3-1.7B-4bit)
- [FFmpeg](https://ffmpeg.org/) · [uv](https://github.com/astral-sh/uv)
- Reference catalog entries link to external music services. Names and marks belong to their respective owners. No endorsement is implied.

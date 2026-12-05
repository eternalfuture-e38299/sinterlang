# Sinter 1.3.0 发布说明

> 版本：`1.3.0`
> 标准库：`std 1.8.0`、`std-lite 0.1.0`
> 发布日期：2026-12-05

Sinter 1.3.0 补全了媒体能力，把学习站点升级为完整语言课程，并显著加快了自举
测试。编译器仍输出普通 C；没有 VM，没有 GC。

## 亮点

### std.audio（miniaudio）

- 源码内 vendored miniaudio `0.11.26`，header-only，编译进静态目标。
- 设备枚举、播放/捕获、WAV/MP3/FLAC 解码、WAV 编码、DSP（增益、裁剪、转换、
  峰值、采样）以及可选的 `ma_engine`（播放、音量、声像、循环、定位）。
- 音频数据一律使用 `bytes` 与 `Pcm` 视图，二进制路径不经过 `str`。
- Ogg Vorbis 需要 `stb_vorbis.c`，不在锁定的 stb 五件套内，因此返回
  `error[E_AUDIO]`，不会静默退化为静音。

### std.image（stb）

- 源码内 vendored 五个 stb 头：`stb_image`、`stb_image_write`、
  `stb_image_resize2`、`stb_truetype`、`stb_rect_pack`。
- PNG/JPG/BMP/TGA/GIF/PSD/HDR 解码；PNG/JPG/BMP/TGA 编码；最近邻/线性/三次
  缩放；字体度量与栅格化；矩形图集打包。
- 像素数据使用 `bytes` 与 `Image`/`ImageView`；`std.image` 可通过 features
  完全关闭，关闭时实现源与符号都不进入构建。

### 内置 LZ4 / Zstandard

`std.archive.lz4` 与 `std.archive.zstd` 不再探测系统静态库，也不通过
`std.dl` 加载 `.so`。LZ4 1.10.0（`lz4.c`、`lz4hc.c`）和 Zstandard 1.5.7
单文件实现放在 `std/archive/vendor/`，由构建前端在模块被 import 时编入目标。
新增 `lz4CompressHC`；`lz4Available()` / `zstdAvailable()` 恒为 true，
损坏或截断数据抛 `E_LZ4` / `E_ZSTD`。二进制路径全部使用 `bytes`。

### Image / Pcm 稳定 ABI

`std.core.media` 增加：

```sinter
pub class Image(val data: bytes, val w: i32, val h: i32, val channels: i32, val stride: i32)
pub class Pcm(val data: bytes, val frames: i32, val channels: i32, val sampleRate: i32, val bits: i32)
```

两者不含类型参数，可以进入 `.sinterlib`。C 布局按字段声明顺序固定，
`uint8_t __destroyed` 最后；跨版本只增不改。借用视图 `ImageView`/`PcmView`
析构时不释放底层 `bytes`。

`tests/cases/shared_abi_media` 用一个真实共享库导出 `Image`/`Pcm`，由 C 客户端
构造、读字段、调用助手并重复 `_del`，验证 ABI 往返。

### 完整语言课程

`site/learn/` 不再只是文档链接，而是 20 章可连续学习的课程：

- 安装、模块、值类型、bytes/文本、表达式、控制流、函数；
- 类、data class、struct、接口、枚举与载荷；
- 泛型、特化、错误与 RAII、注解、编译期执行；
- C 互操作、共享库稳定 ABI、async/await；
- 标准库分层、features/std-lite、工具链与边界。

课程沿用站点原有 Material 3 设计，同时提供可复制的代码块、侧边目录与章节导航。

### 更快的 `check_sinter.sh`

- stage0→1 / 1→2 的产物按源码树、编译器、`VERSION`、`CC` 缓存；
- 生成 C 并行编译后统一链接；
- stage2 直接复用为工具链构建输入，避免重复编译；
- stage2 → stage3 固定点仍严格串行，并比较**全部**生成 `.c/.h`；
- `tests/bench_sinter.sh` 记录串行、并行与 WARM 时间。

本轮实测：

| 项目 | 时间 |
| --- | ---: |
| 1.2.0 基线冷启动 | 446,217 ms |
| 1.3.0 冷启动 | 283,205 ms（−36.5%） |
| 并行 | 285,569 ms |
| WARM | 106,365 ms（−76.2%） |
| 用例 | 21 / 0 |

并行收益受自举和 stage2→stage3 串行限制，因此判据是相对基线的降幅，而不是
绝对秒数或并行加速比。

## 安装

```sh
sh install.sh

export PATH="$HOME/.sinter/bin:$PATH"
export SINTER_HOME="$HOME/.sinter"
export SINTER_STD="$HOME/.sinter/packages/std/1.8.0"

sinter --version        # sinter 1.3.0
sinter-lsp --version    # 1.3.0
```

安装器会安装 `std` 与 `std-lite` 全部包，并保留 `// @lite`、SPDX 与版权注释。

## 发布包

`tool/build_release.sh` 生成 13 个目标：

- Linux：`linux.x64`、`linux.x86`、`linux.arm64`、`linux.arm`
- Windows：`windows.x64`、`windows.x86`、`windows.arm64`
- macOS：`macos.x86`、`macos.arm64`
- Android：`android.arm64`、`android.arm`、`android.x64`、`android.x86`

每个 zip 包含 `sinter`、`sinterd`、`sinter-lsp`、`install.sh` 和离线
`packages/`（`std` + `std-lite`）。产物位于 `build/<target>.zip`，同时生成
`build/SHA256SUMS`。

## 验证

- `check.sh`：232 通过 / 0 失败
- `check_sinter.sh`：21 通过 / 0 失败，stage2/stage3 全部生成 C/H 逐字节一致
- 旧生成 C/H：94/94 字节一致
- 安装后 `sinter init` + `build --run` 通过
- Android 构建与真机验证未改动，保持 1.2.0 基线

## 已知边界

- Ogg Vorbis 不可用，返回 `E_AUDIO`。
- 媒体库是 vendored header-only，不提供 `libminiaudio.a` 或 `libstb.a`。
- Android 的 async 只使用 thread 后端；CPS 后端的 `ucontext` 在 bionic 上不可用。
- 完整跨版本 ABI 兼容仍受“字段/方法/枚举只追加”规则约束；破坏顺序会改变布局。

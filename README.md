
## 🔥 新增极限挑战版：8,928 字节（8.72 KiB）内嵌 100 首诗词壁纸！

受 Demoscene 极限压缩技术启发（附 10KB/96KB 3D 游戏考据），通过手写汇编 + 专用熵编码 + TinyPE 重叠头，将内嵌 100 首全量诗词的水墨壁纸 EXE 压至 **8,928 字节**（比标准汇编版缩小 41.9%）。

👉 **前往 [v1.1.0-extreme 极限版 Release](https://github.com/terrytuqiang/poetry-mini-wallpaper/releases/tag/v1.1.0-extreme) 下载**（含 8,928B 全画面冠军版、9,378B 手写 LZMA 自解压壳版、9,216B 数据编码极限版及源码与考据报告包）。

---


# Poetry Mini Wallpaper · 极简单文件诗词壁纸生成器

> 把内嵌的 100 首诗词直接画成一张 1920×1080 水墨宣纸壁纸并设为 Windows 桌面——**无需 Python、无需数据库、无需字体文件、无需 C 运行库（CRT）**。

这是一个围绕「**单文件体积极致压缩 + 原生极速 + 低内存占用**」打磨出来的实验项目。仓库收录了最终稳定运行的 **三个版本**：
- **两个纯手写 x86-64 汇编版本**（NASM 汇编 + Python 自拼 512 字节单节 PE，**不依赖 MSVC link.exe**）：
  - `asm-top100/`：**通用 Top 100 名诗版**，15,360 字节（15 KB）；
  - `asm-libai/`：**李白专版（繁体名篇 100 首）**，14,848 字节（14.5 KB）。
- **一个零 CRT 的 C 语言版本**：
  - `c-bmp/`：**C 语言输出 24 位 BMP 版**，25,088 字节（24.5 KB），纯 C 代码绘制水墨噪点与水墨山形并写出 BMP 位图。

```
`
├─ 李白繁体专版预览：《靜夜思》《黃鶴樓送孟浩然之廣陵》
└─ 通用版预览：水墨宣纸 + 淡墨远山 + 竖排楷体
`
```

| 李白繁体版《靜夜思》 | 李白繁体版《黃鶴樓送孟浩然之廣陵》 |
| :---: | :---: |
| ![靜夜思](docs/images/libai_jingyesi.jpg) | ![黃鶴樓送孟浩然之廣陵](docs/images/libai_huanghelou.jpg) |

![通用版水墨壁纸](docs/images/poem_sample.jpg)

---

## 一、三个版本横向对比

| 指标 | 通用汇编版 (`asm-top100`) | 李白繁体汇编版 (`asm-libai`) | C/BMP 版 (`c-bmp`) |
|---|---|---|---|
| **单文件大小** | **15,360 字节**（15.0 KiB） | **14,848 字节**（14.5 KiB） | **25,088 字节**（24.5 KiB） |
| **开发语言 / 构建** | 纯 NASM x86-64 汇编 + Python 拼 PE | 纯 NASM x86-64 汇编 + Python 拼 PE | 纯 C（MSVC 零 CRT `/NODEFAULTLIB` 链接） |
| **是否依赖 MSVC link.exe** | **否**（只需 NASM + Python 标准库） | **否**（只需 NASM + Python 标准库） | 是（需 MSVC Build Tools） |
| **内嵌诗词内容** | 知名度 Top 100 古诗词 | **李白最受好评的 100 首名篇（规范繁体）** | 知名度 Top 100 古诗词 |
| **内嵌数据大小** | LZMS 压缩后 7,992 字节 | LZMS 压缩后 7,626 字节 | 预打包字符串池头文件 |
| **绘图与输出方式** | 条带流式渲染 + GDI 楷体竖排 → 分块写 BMP | 条带流式渲染 + GDI 楷体竖排 → 分块写 BMP | 纯 C 整数噪点水墨绘制 → 直写 24 位 BMP |
| **峰值独占私有内存** | **约 3.5 MB** | **约 3.5 MB** | 约 10 MB 级 |
| **单张生成耗时（实测）** | 约 0.10 ~ 0.24 s | 约 0.13 ~ 0.24 s | 约 0.25 s |
| **选诗规则** | 随机抽一首 + `poem_last.idx` 防与上次重复 | 随机抽一首 + `libai_last.idx` 防与上次重复 | 支持按日期或种子 |
| **默认壁纸输出路径** | `D:\PoetryMini\poem-wallpaper.bmp` | `D:\PoetryMini\libai-wallpaper.bmp` | 见源码默认配置 / `--out` 指定 |
| **PE 静态导入 DLL** | `kernel32` / `user32` / `gdi32` / `advapi32`（另运行时动态加载系统自带 `cabinet.dll` 解压内嵌数据） | 同左 | `kernel32` / `user32` / `gdi32` / `advapi32` |

### 运行环境要求
- **Windows 10 / Windows 11（64 位）**，无需安装 Python、SQLite、.NET 或任何运行库。
- 字体直接使用系统自带的 **「华文楷体」（STKaiti）**，不内嵌字体文件（所以换成繁体字体覆盖也不影响文件大小）。
- 内嵌诗词压缩使用 **Windows 系统自带的 `cabinet.dll`**（LZMS 算法）解压，程序内无需自带解压器代码。

---

## 二、快速使用（直接跑成品）

每个子目录下都已经附带了**预编译好的 `.exe`**，也可以从仓库的 **GitHub Releases** 页面直接下载三个 `.exe`：

- `poem-wallpaper-asm.exe`：通用 100 首汇编版（15,360 B）
- `libai-poetry-asm.exe`：李白繁体 100 首汇编版（14,848 B）
- `poem-wallpaper-c-bmp.exe`：C/BMP 版（25,088 B）

- **双击运行（无参数）**：自动随机抽一首（保证跟上一张不同），生成 BMP 并立即更换桌面壁纸。程序无窗口静默运行约 0.2 秒后退出。
- **常用命令行参数**（汇编版支持）：
  - `--out "路径.bmp"`：只把壁纸写到指定路径，**不替换当前桌面壁纸**（适合先预览）；
  - `--seed 123`：指定随机种子（取模 100 选诗，可用于复现某首诗）；
  - `--no-apply`：生成到默认路径但不调用系统换壁纸接口。

> 提示：如果你希望用 Windows「任务计划程序」每天定时更换壁纸，新建一个每天执行的任务，「程序或脚本」填 exe 的绝对路径、参数留空即可（开启「如果错过了计划开始时间，请立即启动任务」更保险）。

---

## 三、目录与一键构建

```
.
├── asm-top100/             # 通用 Top 100 汇编版
│   ├── wallpaper.asm       #   纯 NASM 汇编源码（条带流式渲染、LZMS 运行时解压、随机防重选诗）
│   ├── gen_lzms.py         #   把 poems100.json 打包并压缩为 poems_lzms.bin（调系统 cabinet.dll）
│   ├── poems100.json       #   内嵌 Top 100 诗词原文
│   ├── poems_lzms.bin      #   预压缩好的 7,992 字节数据块
│   ├── build_pe.py         #   NASM 扁平汇编 + Python struct 拼 512B 单节 PE 头
│   └── poem-wallpaper.exe  #   预编译成品（15,360 B）
├── asm-libai/              # 李白繁体 100 首专版（内嵌 20 字节记录支持 8 句五律）
│   ├── libai.asm
│   ├── gen_lzms.py
│   ├── libai_poems100.json
│   ├── poems_lzms.bin
│   ├── build_pe.py
│   └── libai-poetry.exe
├── c-bmp/                  # C 输出 BMP 版本
│   ├── tiny-bmp.c          #   零 CRT C 源码
│   ├── poems100_packed.h   #   C 内嵌诗词数据头文件
│   ├── build.bat / build.ps1 #  MSVC /NODEFAULTLIB 构建脚本（自动用 vswhere 找 cl.exe）
│   └── poem-wallpaper-c-bmp.exe
├── tools/nasm/             # 随仓库附带的便携 NASM（含 BSD LICENSE），汇编版开箱即编
├── docs/
│   ├── DEV_LOG.md          # ★ 详尽开发曲折与踩坑复盘全记录（强烈推荐阅读）
│   └── images/             # 预览图
└── scripts/                # 李白选诗辅助脚本参考
```

### 1. 构建汇编版（不需要 Visual Studio / MSVC）

只需要 Python 3（标准库即可）。仓库已内置便携 `nasm.exe`（在 `tools/nasm/`），在子目录直接运行：

```bash
cd asm-top100
python gen_lzms.py      # 可选：重新生成内嵌 LZMS 数据（自带 poems_lzms.bin 时可直接跳过）
python build_pe.py      # 产出 poem-wallpaper.exe

cd ../asm-libai
python gen_lzms.py
python build_pe.py      # 产出 libai-poetry.exe
```

**可复现构建（Reproducible Build）**：本项目打包器不写入时间戳或随机字节，`build_pe.py` 在相同 Python/NASM 版本下编译出的二进制 SHA256 与仓库内预编译及线上实际使用的 exe **完全一致**。本项目提交前已实测两个版本均哈希一致。

### 2. 构建 C/BMP 版

需要本机安装 Visual Studio Build Tools（勾选 C++ 桌面开发工具链）：

```bat
cd c-bmp
build.bat
```

脚本会自动通过 `vswhere` 寻找 `cl.exe` 和 `link.exe`，使用零 CRT 参数（`/NODEFAULTLIB /ENTRY:start /O1 /GL /GS-` 与手写 `memset`/`memcpy` 内联汇编指令）链接出约 25 KB 的单文件。

---

## 四、常见问题 FAQ（Windows 桌面显示实用技巧）

### Q1：浅色水墨壁纸上，桌面文件名是白色看不清怎么办？
**不用改壁纸程序！** 这是 Windows 桌面文字显示机制问题：当「在桌面上为图标标签使用阴影」关闭（`ListviewShadow=0`）且系统处于深色模式时，Windows 会画纯白无描边文字。开启标签阴影即可让它变成清晰的深色字带描边（且保留你的深色任务栏）：
1. 按 `Win + R`，输入 `sysdm.cpl` 回车；
2. 「高级」选项卡 → 性能「设置」→ 勾选「**在桌面上为图标标签使用阴影**」→ 确定。

### Q2：双击运行了，感觉「桌面没换」？
两个最常见原因：① 你的主显示器被最大化窗口挡住了，壁纸其实已经换到被挡住的桌面上（可以按 `Win + D` 显示桌面检查）；② 早期版本按「日期」固定选诗，当天重复运行会生成完全相同的一首诗，肉眼看着就像没变。本仓库两个汇编版已改为 **随机抽诗 + 记录上次序号去重**，每运行一次必定换一首不同的诗。

### Q3：「要用汇编写还能更小一点吗？」加图标会大多少？
- 换纯汇编后，我们从 C 零 CRT 版的 25,088 B 砍到了 **14,336 ~ 15,360 B**（缩小约 43%），关键靠的是 **内嵌数据用系统 LZMS 压缩到 7.6 KB + 手写极简绘图代码 + 自制 512B 单节 PE 头**。详细故事见 [开发曲折记录](docs/DEV_LOG.md)。
- **加 EXE 图标（.rsrc 资源节）实测**：只内嵌 16×16 图标约 **+1.5 KB**；只内嵌 32×32 约 **+3 KB**；同时内嵌 `16×16 + 32×32` 两档约 **+3 ~ 4 KB**；再加 48×48 三档约 **+9.5 KB**；若内嵌 256×256 高清大头像会多约 **46 KB**。想保持极简体积，建议不加图标或只加 16+32 两档。

---

## 五、开源协议与致谢

- **代码**：以 [MIT License](./LICENSE) 开源。
- **诗词文本**：中国古典诗词原作属于**公有领域**；文本整理与检索索引参考了开源项目 [chinese-poetry/chinese-poetry](https://github.com/chinese-poetry/chinese-poetry)（MIT License）的数据，并按诗词文本原始古籍面貌提供。
- **便携 NASM**：`tools/nasm/nasm.exe` 来自 NASM 官方发行版，遵循 **BSD 2-Clause License**（许可证全文见 `tools/nasm/LICENSE`）。

---

## 六、阅读更多
从 34 万首诗词数据到 14 KB 汇编程序，中间踩过无数次的内存越界、栈不对齐崩溃、导入表错位、LZMS 内存叠加、选诗去重陷阱、简繁转换错字…… 全部真实过程与根因分析都详细写在这里：

**👉 [《开发曲折与踩坑全记录》（docs/DEV_LOG.md）](./docs/DEV_LOG.md)**

# asm-top100 · 通用 Top 100 诗词汇编版

- **大小**：15,360 字节（预编译文件 poem-wallpaper.exe）。
- **数据**：内嵌 Top 100 诗词，LZMS 压缩为 7,992 字节，运行时由系统 cabinet.dll 解压。
- **渲染**：1920×40（225 KB）条带流式渲染，GDI 竖排楷体 + 宣纸噪点 + 远山 + 印章，直接写 BMP。
- **构建**：在子目录运行 python build_pe.py（数据已在 poems_lzms.bin 中），无需 MSVC。

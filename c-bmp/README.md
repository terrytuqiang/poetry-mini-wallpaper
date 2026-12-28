# c-bmp · C 语言零 CRT 输出 BMP 版

- **大小**：25,088 字节（预编译文件 poem-wallpaper-c-bmp.exe）。
- **原理**：纯 C 编写，使用 MSVC /NODEFAULTLIB 关闭标准 C 运行库，自行实现内存函数，直接计算像素并写入 24 位 BMP 文件。
- **构建**：运行 build.bat（需安装 Visual Studio Build Tools，脚本自动用 vswhere 查找 cl.exe 和 link.exe）。

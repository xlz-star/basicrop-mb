# Basicrop

图片裁剪小工具。

> 本项目用 [Moonbow](https://github.com/xlz-star/moonbow)（mb）框架改写自 [b-fuze/basicrop](https://github.com/b-fuze/basicrop)。原版使用 Rust 和 GPUI，这一版使用 MoonBit。

## 功能

- 在图片上拖动选区，或直接输入 X、Y、宽、高，单位是原图像素
- 支持 AVIF、BMP、farbfeld、GIF、HDR、ICO、JPEG、OpenEXR、PNG、PNM、QOI、TGA、TIFF 和 WebP，动图只取第一帧
- `Enter` 保存并退出，`Esc` 不保存退出

## 运行

先安装 [MoonBit 工具链](https://www.moonbitlang.com/download/)、Node.js 和系统的 C 编译器，然后在仓库根目录执行：

```sh
moon run main -- photo.jpg              # 保存为 photo.cropped.jpg
moon run main -- photo.jpg output.png   # 按输出文件的扩展名选格式
```

选区没有改动时不会写文件，加 `-f` 可以强制保存。

项目使用 Moonbow 0.13。装了它的命令行工具 [mb](https://github.com/xlz-star/moonbow/tree/main/cli)（0.14.0 以上）的话，也可以用：

```sh
mb build   # 打包成桌面应用，macOS 上是 _build/macos/release/ 里的 .app
```

目前只在 macOS 上验证过构建、测试和运行。`cmd/` 下有安卓、iOS、鸿蒙的入口代码，但没有配套的原生工程，还不能直接打包。

## 和原版的关系

基于原版的 [1222e83c](https://github.com/b-fuze/basicrop/tree/1222e83c) 版改写。命令行、控件和交互沿用原版。这一版新增了自适应工具栏，图片的解码和导出放在单独的进程里。

这是独立维护的改写版，这一版的问题请提到本仓库，不要打扰原作者。

## 许可证

MIT，与原版相同，原作者的版权声明见 [LICENSE](LICENSE)。依赖的许可证见 [NOTICE](NOTICE) 和 [licenses/](licenses/)。

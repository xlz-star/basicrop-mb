///|
/// 原图只在工作进程中解码一次，保存时使用同一份像素。即使文件在拖选期间
/// 被替换，也不会把用户选定的坐标套在另一张图片上。
fn preview_image(source : @crop.Source, key : String) -> @ui.ImageSource raise {
  let original = source.image
  let edge = original.width.max(original.height)
  let preview = if edge <= 2048 {
    original
  } else {
    let scaled = (n : Int32) => {
      (n.to_int64() * 2048L / edge.to_int64()).to_int().max(1)
    }
    original.scale(
      scaled(original.width),
      scaled(original.height),
      sampling=Bilinear,
    )
  }
  @ui.ImageSource::Rgba(
    key~,
    width=preview.width,
    height=preview.height,
    pixels=preview.pixels,
  )
}

///|
#derive(ToJson, FromJson)
priv enum Reply {
  Preview(Int32, Int32, Int32, Int32)
  Saved(Bool)
  Failed(String)
}

///|
async fn reply(value : Reply) -> Unit {
  @stdio.stdout.write(@utf8.encode(Json(value).stringify() + "\n"))
}

///|
/// Moonbow 的进程流按行传输，分块编码避免产生一份整图大小的 UTF-16 字符串。
async fn send_preview(source : @crop.Source) -> Unit {
  guard preview_image(source, "") is Rgba(width~, height~, pixels~, ..) else {
    fail("Invalid preview")
  }
  reply(Preview(source.image.width, source.image.height, width, height))
  let mut start = 0
  while start < pixels.length() {
    let end = (start + 49152).min(pixels.length())
    @stdio.stdout.write(@utf8.encode(@base64.encode(pixels[start:end]) + "\n"))
    start = end
  }
}

///|
/// 桌面程序的后台入口。用户路径走标准输入，不经过命令行转义。
pub async fn run_worker() -> Bool {
  guard @env.args() is [_, "--basicrop-worker"] else { return false }
  let input = @io.Utf8Reader(@stdio.stdin)
  guard input.read_line() is Some(line) else { return true }
  let request : Request = @json.from_json(@json.parse(line))
  let source = @crop.decode(@fs.read_file(request.input)) catch {
    err => {
      reply(Failed("Failed to load image \{request.input}: \{err}"))
      return true
    }
  }
  send_preview(source) catch {
    err => {
      reply(Failed("Failed to prepare preview: \{err}"))
      return true
    }
  }
  while input.read_line() is Some(line) {
    let (x, y, width, height) : (Int32, Int32, Int32, Int32) = @json.from_json(
      @json.parse(line),
    )
    let saved = request.save(source, { x, y, width, height, }) catch {
      err => {
        reply(Failed("Failed to save \{request.output}: \{err}"))
        continue
      }
    }
    reply(Saved(saved))
    break
  }
  true
}

///|
fn status_view(label : String) -> @ui.Div {
  @ui.div()
  .size_full()
  .flex_row()
  .items_center()
  .justify_center()
  .bg(background)
  .text_color(foreground)
  .child(label)
}

///|
priv struct Loading {
  focus : @ui.FocusHandle
}

///|
impl @ui.Render for Loading with fn render(self, _, _) {
  status_view("Loading image...")
  .track_focus(self.focus)
  .on_key_down((e, _, _) => if e.keystroke.key == "escape" { @env.exit(0) })
  .into_any()
}

///|
fn fatal(message : String) -> Unit {
  eprintln(message)
  @env.exit(1)
}

///|
fn start_worker(window : @ui.Window, app : @ui.App, request : Request) -> Unit {
  let focus = app.focus_handle()
  window.set_root(app.new_entity(_ => Loading::{ focus, }))
  focus.focus(window)
  let mut pending : (@crop.Rect, Int32, Int32, Buffer)? = None
  let mut editor : @ui.Entity[Editor]? = None
  let worker = @worker.spawn(
    app,
    ["--basicrop-worker"],
    Json(request).stringify(),
    (worker, bytes, app) => {
      let line = @utf8.decode_lossy(bytes)
      if pending is Some((bounds, width, height, data)) {
        let chunk = @base64.decode(line) catch {
          _ => return fatal("Invalid image data from worker")
        }
        data.write_bytesview(chunk[:])
        if data.length() == width * height * 4 {
          pending = None
          let image = @ui.ImageSource::Rgba(
            key=request.input,
            width~,
            height~,
            pixels=data.to_bytes(),
          )
          editor = Some(
            mount(
              window,
              app,
              bounds,
              image,
              rect => {
                worker.send(
                  Json((rect.x, rect.y, rect.width, rect.height)).stringify(),
                )
              },
              () => window.request_close() |> ignore,
            ),
          )
          window.refresh()
        }
        return
      }
      let response : Reply = @json.from_json(@json.parse(line)) catch {
        _ => return fatal("Invalid response from image worker")
      }
      match response {
        Preview(w, h, width, height) =>
          pending = Some(
            (
              @crop.Rect::full(w, h),
              width,
              height,
              Buffer(capacity=width * height * 4),
            ),
          )
        Failed(message) => {
          guard editor is Some(root) else { return fatal(message) }
          eprintln(message)
          root.update(app, (state, cx) => {
            state.saving = false
            state.error = Some(message)
            cx.notify()
          })
        }
        Saved(saved) => {
          if saved {
            println(
              "info: cropped and saved image successfully to: \{request.output}",
            )
          } else {
            println("info: image not cropped and --force not specified")
          }
          worker.cancel()
          window.request_close() |> ignore
        }
      }
    },
    interactive=true,
    on_finished=(code, _) => fatal("Image worker exited unexpectedly (\{code})"),
  ) catch {
    @process.ProcessError(message) => return fatal(message)
  }
  window.on_closed(() => worker.cancel())
}

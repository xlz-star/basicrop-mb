///|
/// 原图只在工作端解码一次，保存时使用同一份像素。即使文件在拖选期间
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
/// 原样显示给用户的说明。`fail` 会在前面加上源码位置。
priv suberror ImageError {
  ImageError(String)
}

///|
impl Show for ImageError with fn output(self, logger) {
  let ImageError(message) = self
  logger.write_string(message)
}

///|
fn to_bytes(value : Json) -> Bytes {
  @utf8.encode(value.stringify())
}

///|
/// 工作端的处理函数，`main` 的第一句把它交给 `@worker.serve`。
pub fn register(registry : @worker.Registry) -> Unit {
  let mut opened : (Request, @crop.Source)? = None
  registry.handle("open", (input, call) => {
    let request : Request = @json.from_json(@json.parse(@utf8.decode(input)))
    let source = @crop.decode(@fs.read_file(request.input)) catch {
      err => raise ImageError("Failed to load image \{request.input}: \{err}")
    }
    let preview = preview_image(source, "") catch {
      err => raise ImageError("Failed to prepare preview: \{err}")
    }
    guard preview is Rgba(width~, height~, pixels~, ..) else {
      raise ImageError("Invalid preview")
    }
    opened = Some((request, source))
    // 尺寸先作为进度送出，结果就只有像素，主线程不用再复制一份。
    call.progress(
      to_bytes(Json((source.image.width, source.image.height, width, height))),
    )
    pixels
  })
  registry.handle("save", (input, _) => {
    guard opened is Some((request, source)) else {
      raise ImageError("No image is open")
    }
    let (x, y, width, height) : (Int32, Int32, Int32, Int32) = @json.from_json(
      @json.parse(@utf8.decode(input)),
    )
    let saved = request.save(source, { x, y, width, height, }) catch {
      err => raise ImageError("Failed to save \{request.output}: \{err}")
    }
    to_bytes(Json(saved))
  })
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
fn start(window : @ui.Window, app : @ui.App, request : Request) -> Unit {
  let focus = app.focus_handle()
  window.set_root(app.new_entity(_ => Loading::{ focus, }))
  focus.focus(window)
  // 原图只在工作端里，崩溃后无法接着保存。
  let pool = @worker.Pool::new(app, on_crash=(reason, _) => {
    fatal("Image worker exited unexpectedly: \{reason}")
  })
  window.on_closed(() => pool.close())
  let mut editor : @ui.Entity[Editor]? = None
  let mut size = (0, 0, 0, 0)
  fn save(rect : @crop.Rect) -> Unit {
    pool.call(
      "save",
      to_bytes(Json((rect.x, rect.y, rect.width, rect.height))),
      (result, app) => {
        match result {
          Ok(saved) => {
            if saved == b"true" {
              println(
                "info: cropped and saved image successfully to: \{request.output}",
              )
            } else {
              println("info: image not cropped and --force not specified")
            }
            window.request_close() |> ignore
          }
          Err(Closed) => ()
          Err(error) => {
            let message = "\{error}"
            eprintln(message)
            guard editor is Some(root) else { return }
            root.update(app, (state, cx) => {
              state.saving = false
              state.error = Some(message)
              cx.notify()
            })
          }
        }
      },
    )
    |> ignore
  }

  pool.call(
    "open",
    to_bytes(Json(request)),
    (result, app) => {
      match result {
        Ok(pixels) => {
          let (w, h, width, height) = size
          let image = @ui.ImageSource::Rgba(
            key=request.input,
            width~,
            height~,
            pixels~,
          )
          editor = Some(
            mount(window, app, @crop.Rect::full(w, h), image, save, () => {
              window.request_close() |> ignore
            }),
          )
          window.refresh()
        }
        Err(Closed) => ()
        Err(error) => fatal("\{error}")
      }
    },
    on_progress=(data, _) => {
      size = @json.from_json(@json.parse(@utf8.decode(data))) catch {
        _ => return fatal("Invalid response from image worker")
      }
    },
  )
  |> ignore
}

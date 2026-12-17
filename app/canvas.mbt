///|
/// 绘制与指针事件都是逻辑坐标。拖动锚点使用原图像素，窗口缩放时保持不变。
fn source_edge(
  frame : @scene.Bounds,
  size : @crop.Rect,
  point : @ui.Point,
) -> (Int32, Int32) {
  (
    @crop.pixel_edge(point.x, frame.x, frame.width, size.width),
    @crop.pixel_edge(point.y, frame.y, frame.height, size.height),
  )
}

///|
fn Editor::drag_to(
  self : Editor,
  frame : @scene.Bounds,
  point : @ui.Point,
  release~ : Bool,
  cx : @ui.Context[Editor],
) -> Unit {
  guard self.drag is Some(drag) else { return }
  let current = source_edge(frame, self.bounds, point)
  let selection = @crop.Rect::between(drag.start, current).unwrap_or(
    drag.original,
  )
  if release {
    self.drag = None
  }
  if selection != self.selection {
    self.select(selection, cx, replace_all=true)
  } else if release {
    cx.notify()
  }
}

///|
fn shade(
  window : @ui.Window,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
) -> Unit {
  if width > 0.0 && height > 0.0 {
    window.paint_quad(
      @scene.Bounds::new(x, y, width, height),
      background=@scene.rgba(0x000000C8U),
    )
  }
}

///|
fn Editor::paint(
  self : Editor,
  frame : @scene.Bounds,
  window : @ui.Window,
) -> Unit {
  window.paint_image(self.preview, frame)
  let r = self.selection
  let bounds = self.bounds
  let sx = frame.width / Float::from_int(bounds.width)
  let sy = frame.height / Float::from_int(bounds.height)
  let selection = @scene.Bounds::new(
    frame.x + Float::from_int(r.x) * sx,
    frame.y + Float::from_int(r.y) * sy,
    Float::from_int(r.width) * sx,
    Float::from_int(r.height) * sy,
  )
  if self.drag is Some(drag) && drag.original != r {
    window.paint_quad(
      selection,
      background=@scene.rgba(0x709EBE7FU),
      border_color=@scene.rgba(0x709EBEAFU),
      border_widths=@scene.Edges::all(1.0),
    )
  } else if r != bounds {
    shade(window, frame.x, frame.y, frame.width, selection.y - frame.y)
    shade(
      window,
      frame.x,
      selection.bottom(),
      frame.width,
      frame.bottom() - selection.bottom(),
    )
    shade(window, frame.x, selection.y, selection.x - frame.x, selection.height)
    shade(
      window,
      selection.right(),
      selection.y,
      frame.right() - selection.right(),
      selection.height,
    )
  }
}

///|
fn Editor::canvas(self : Editor, cx : @ui.Context[Editor]) -> @ui.Canvas {
  let entity = cx.entity()
  let size = self.bounds
  @ui.canvas((viewport, window) => {
    guard !viewport.is_empty() else { return }
    let frame = @ui.ObjectFit::Contain.fit(viewport, size.width, size.height)
    self.paint(frame, window)
    // 在工具栏或窗口外松手也要结束拖动。
    window.on_mouse_event((event, phase, window, app) => {
      guard phase is Capture else { return }
      match event {
        Down(e) if e.button is Left &&
          viewport.contains(e.position.x, e.position.y) =>
          entity.update(app, (editor, cx) => {
            editor.focus.focus(window)
            editor.drag = Some({
              start: source_edge(frame, size, e.position),
              original: editor.selection,
            })
            cx.notify()
          })
        Move(e) if self.drag is Some(_) =>
          entity.update(app, (editor, cx) => {
            editor.drag_to(frame, e.position, release=false, cx)
          })
        Up(e) if e.button is Left && self.drag is Some(_) => {
          entity.update(app, (editor, cx) => {
            editor.drag_to(frame, e.position, release=true, cx)
          })
          window.stop_propagation()
        }
        _ => ()
      }
    })
  }).flex_1()
}

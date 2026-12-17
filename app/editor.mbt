///|
priv enum Component {
  X
  Y
  Width
  Height
}

///|
fn Component::value(self : Component, r : @crop.Rect) -> Int32 {
  match self {
    X => r.x
    Y => r.y
    Width => r.width
    Height => r.height
  }
}

///|
/// 移动起点时可能需要缩短选框，至少保留一个像素。
fn Component::change(
  self : Component,
  r : @crop.Rect,
  n : Int32,
  image : @crop.Rect,
) -> @crop.Rect {
  match self {
    X => {
      let x = n.clamp(min=0, max=image.width - 1)
      { ..r, x, width: r.width.min(image.width - x), }
    }
    Y => {
      let y = n.clamp(min=0, max=image.height - 1)
      { ..r, y, height: r.height.min(image.height - y), }
    }
    Width => { ..r, width: n.clamp(min=1, max=image.width - r.x), }
    Height => { ..r, height: n.clamp(min=1, max=image.height - r.y), }
  }
}

///|
priv struct Field {
  component : Component
  input : @ui.Entity[@ui.TextInput]
  mut valid : Bool
}

///|
priv struct Drag {
  start : (Int32, Int32)
  original : @crop.Rect
}

///|
priv struct Editor {
  bounds : @crop.Rect
  submit : (@crop.Rect) -> Unit raise
  mut saving : Bool
  preview : @ui.ImageSource
  focus : @ui.FocusHandle
  fields : Array[Field]
  done : () -> Unit
  mut selection : @crop.Rect
  mut drag : Drag?
  mut error : String?
}

///|
fn Field::sync(self : Field, value : Int32, app : @ui.App) -> Unit {
  self.valid = true
  let text = value.to_string()
  if self.input.read(app).text() != text {
    self.input.update(app, (input, cx) => input.set_text(text, cx))
  }
}

///|
fn Editor::select(
  self : Editor,
  next : @crop.Rect,
  cx : @ui.Context[Editor],
  replace_all~ : Bool = false,
) -> Unit {
  let previous = self.selection
  self.selection = next
  self.error = None
  for field in self.fields {
    let value = field.component.value(next)
    if replace_all || value != field.component.value(previous) {
      field.sync(value, cx.app())
    }
  }
  cx.notify()
}

///|
fn Editor::edit(
  self : Editor,
  field : Field,
  n : Int32,
  cx : @ui.Context[Editor],
) -> Unit {
  let next = field.component.change(self.selection, n, self.bounds)
  // 输入越界时，即使选框不变也要回填修正后的数字。
  if next == self.selection {
    field.sync(field.component.value(next), cx.app())
  }
  self.select(next, cx)
}

///|
fn Field::new(component : Component, cx : @ui.Context[Editor]) -> Field {
  let input = cx.new_entity(cx => {
    let style : @ui.TextInputStyle = {
      ..@ui.TextInputStyle::default(),
      padding_x: 4.0,
      padding_y: 1.0,
      caret_color: accent,
      selection_color: @scene.rgba(0x438DE880U),
      corner_radius: 4.0,
      border_width: 0.0,
      background: @scene.transparent,
    }
    @ui.TextInput::new(cx, style~, keyboard_type=Number)
  })
  let field = Field::{ component, input, valid: true, }
  cx.observe(input, (editor, input, cx) => {
    let text = input.read(cx.app()).text()
    if field.valid && text == component.value(editor.selection).to_string() {
      return
    }
    let n = @string.parse_int(text.trim(), radix=10) catch {
      _ => {
        field.valid = false
        editor.error = None
        cx.notify()
        return
      }
    }
    editor.edit(field, n, cx)
  })
  |> ignore
  field
}

///|
priv enum Command {
  Reset
  Cancel
  Confirm
}

///|
fn Editor::apply(
  self : Editor,
  command : Command,
  window : @ui.Window,
  cx : @ui.Context[Editor],
) -> Unit {
  if self.saving {
    return
  }
  match command {
    Reset => {
      self.focus.focus(window)
      self.drag = None
      self.select(self.bounds, cx, replace_all=true)
    }
    Cancel => {
      println("info: image crop canceled")
      (self.done)()
    }
    Confirm => {
      guard self.fields.all(field => field.valid) && self.drag is None else {
        return
      }
      (self.submit)(self.selection) catch {
        err => {
          self.error = Some("Failed to submit crop: \{err}")
          cx.notify()
          return
        }
      }
      self.saving = true
      self.focus.focus(window)
      cx.notify()
    }
  }
}

///|
let confirm : @ui.Action = @ui.action("basicrop.confirm")

///|
let cancel : @ui.Action = @ui.action("basicrop.cancel")

///|
fn mount(
  window : @ui.Window,
  app : @ui.App,
  bounds : @crop.Rect,
  preview : @ui.ImageSource,
  submit : (@crop.Rect) -> Unit raise,
  done : () -> Unit,
) -> @ui.Entity[Editor] {
  app.bind_keys([
    @ui.KeyBinding::new("enter", confirm),
    @ui.KeyBinding::new("escape", cancel),
  ])
  let focus = app.focus_handle()
  let root = app.new_entity(cx => {
    let components : Array[Component] = [X, Y, Width, Height]
    let fields = components.map(component => Field::new(component, cx))
    Editor::{
      bounds,
      submit,
      saving: false,
      preview,
      focus,
      fields,
      done,
      selection: bounds,
      drag: None,
      error: None,
    }
  })
  // set_text 会通知观察者，先完成父实体的初始化。
  root.update(app, (editor, cx) => {
    editor.select(editor.selection, cx, replace_all=true)
  })
  window.set_root(root)
  focus.focus(window)
  window.observe_active((active, _, app) => {
    if !active && root.read(app).drag is Some(_) {
      root.update(app, (editor, cx) => {
        editor.drag = None
        cx.notify()
      })
    }
  })
  |> ignore
  root
}

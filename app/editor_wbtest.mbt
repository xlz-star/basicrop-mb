///|
fn pointer(window : @ui.Window, point : @ui.Point, down : Bool) -> Unit {
  let modifiers = @ui.Modifiers::none()
  if down {
    window.dispatch_mouse_event(
      Down({ position: point, button: Left, modifiers, }),
    )
  } else {
    window.dispatch_mouse_event(
      Up({ position: point, button: Left, modifiers, }),
    )
  }
}

///|
fn click(window : @ui.Window, x : Float, y : Float) -> Unit {
  pointer(window, { x, y, }, true)
  pointer(window, { x, y, }, false)
}

///|
fn key(window : @ui.Window, key : String) -> Unit {
  window.dispatch_key_down({
    keystroke: @ui.Keystroke::parse(key),
    is_held: false,
  })
  |> ignore
}

///|
fn inside_image(window : @ui.Window, x : Float, y : Float) -> @ui.Point {
  let bounds = window.scene().images()[0].bounds
  {
    x: (bounds.x + x * bounds.width) / window.scale(),
    y: (bounds.y + y * bounds.height) / window.scale(),
  }
}

///|
test "reverse drag, resize and export preserve source pixels beyond the preview texture" {
  let app = @ui.App::new()
  let window = @ui.Window::new(app)
  let output = temporary_output(".png")
  let source = fixture(5120, 32)
  let request : Request = {
    input: "large.qoi",
    output,
    force: false,
    infer_format: false,
  }
  let mut saved = false
  let editor = mount(
    window,
    app,
    source.bounds(),
    preview_image(source, request.input),
    rect => saved = try! request.save(source, rect),
    () => abort("unexpected cancel"),
  ).read(app)
  window.render_root(850.0, 510.0, 2.0) |> ignore
  pointer(window, inside_image(window, 0.875, 0.75), true)
  window.dispatch_mouse_event(
    Move({
      position: inside_image(window, 0.75, 0.375),
      modifiers: @ui.Modifiers::none(),
    }),
  )
  assert_eq(editor.fields[2].input.read(app).text(), "640")
  pointer(window, inside_image(window, 0.75, 0.25), false)
  assert_eq(editor.fields[0].input.read(app).text(), "3840")
  assert_eq(editor.fields[1].input.read(app).text(), "8")
  assert_eq(editor.fields[3].input.read(app).text(), "16")
  window.render_root(352.0, 780.0, 3.0) |> ignore
  key(window, "enter")
  assert_true(saved)
  assert_true(editor.saving)
  let result = @crop.decode(@fs.read_file(output)).image
  defer @fs.remove_file(output)
  assert_eq(result.width, 640)
  assert_eq(result.height, 16)
  assert_eq(result.pixel(0, 0).rgba8(), source.image.pixel(3840, 8).rgba8())
  assert_eq(result.pixel(639, 15).rgba8(), source.image.pixel(4479, 23).rgba8())
}

///|
test "drag beyond image, reset, invalid edits, stepper, Escape while editing" {
  let app = @ui.App::new()
  app.text_system().load_system_fonts() |> ignore
  let window = @ui.Window::new(app)
  let output = temporary_output(".png")
  let request : Request = {
    input: "grid.qoi",
    output,
    force: true,
    infer_format: false,
  }
  let mut closed = false
  let source = fixture(120, 80)
  let editor = mount(
    window,
    app,
    source.bounds(),
    preview_image(source, request.input),
    rect => ignore(try! request.save(source, rect)),
    () => closed = true,
  ).read(app)
  fn render() {
    window.render_root(850.0, 510.0, 1.25) |> ignore
  }
  render()
  pointer(window, inside_image(window, 0.5, 0.25), true)
  pointer(window, { x: 900.0, y: 680.0, }, false)
  assert_true(editor.selection == { x: 60, y: 20, width: 60, height: 60, })
  render()
  click(window, 800.0, 31.0)
  assert_true(editor.selection == @crop.Rect::full(120, 80))
  render()
  click(window, 81.0, 28.0)
  render()
  window.dispatch_ime_selection((0, 1))
  window.dispatch_ime_commit("invalid")
  key(window, "enter")
  assert_false(closed)
  window.dispatch_ime_selection((0, 7))
  window.dispatch_ime_commit("500")
  assert_eq(editor.fields[0].input.read(app).text(), "119")
  assert_eq(editor.fields[2].input.read(app).text(), "1")
  render()
  key(window, "down")
  assert_eq(editor.selection.x, 118)
  render()
  click(window, 125.0, 28.0)
  assert_eq(editor.selection.x, 119)
  window.render_root(352.0, 620.0, 2.0) |> ignore
  click(window, 37.0, 20.0)
  assert_eq(editor.selection.x, 118)
  window.render_root(352.0, 620.0, 2.0) |> ignore
  click(window, 158.0, 20.0)
  assert_eq(editor.fields[0].input.read(app).text(), "119")
  window.render_root(352.0, 620.0, 2.0) |> ignore
  key(window, "down")
  assert_eq(editor.selection.x, 118)
  key(window, "escape")
  assert_true(closed)
  assert_false(@fs.path_exists(output))
}

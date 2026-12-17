///|
pub let background : @scene.Rgba = @scene.rgb(0xFAFAFAU)

///|
let foreground : @scene.Rgba = @scene.rgb(0x202020U)

///|
let border : @scene.Rgba = @scene.rgb(0xD0D0D0U)

///|
let accent : @scene.Rgba = @scene.rgb(0x397FB8U)

///|
let invalid : @scene.Rgba = @scene.rgb(0xB42318U)

///|
fn control_style(box : @ui.Div, dark : Bool) -> @ui.Div {
  box
  .hover(s => {
    s.bg(if dark { @scene.rgb(0x333333U) } else { @scene.rgb(0xF1F1F1U) })
  })
  .active(s => {
    s.bg(if dark { @scene.rgb(0x454545U) } else { @scene.rgb(0xE5E5E5U) })
  })
}

///|
fn Field::control(
  self : Field,
  narrow : Bool,
  cx : @ui.Context[Editor],
  window : @ui.Window,
) -> @ui.Div {
  let label = match self.component {
    X => "X:"
    Y => "Y:"
    Width => if narrow { "W:" } else { "Width:" }
    Height => if narrow { "H:" } else { "Height:" }
  }
  let dark = window.appearance() is Dark
  let focused = self.input.read(cx.app()).focus_handle().is_focused(window)
  let stroke = if !self.valid {
    invalid
  } else if focused {
    accent
  } else if dark {
    @scene.rgb(0x303030U)
  } else {
    border
  }
  let stepper = @kit.NumberInput::new(
    label,
    self.input,
    cx.listener((editor, delta, _, cx) => {
      editor.edit(self, self.component.value(editor.selection) + delta, cx)
    }),
  )
  @ui.div()
  .flex_row()
  .items_center()
  .gap(if narrow { 4.0 } else { 8.0 })
  .child(label)
  .child(
    stepper
    .render(
      window,
      size=24,
      separator=if dark { @scene.rgb(0x393939U) } else { border },
    )
    .flex_1()
    .bg(if dark { @scene.rgb(0x0A0A0AU) } else { @scene.rgb(0xFFFFFFU) })
    .text_color(if dark { @scene.rgb(0xFAFAFAU) } else { foreground })
    .border(1.0)
    .border_color(stroke)
    .rounded(5.0),
  )
}

///|
fn button(
  command : Command,
  cx : @ui.Context[Editor],
  dark : Bool,
  compact~ : Bool = false,
  enabled~ : Bool = true,
) -> @ui.Div {
  let (label, icon) : (String, @icons.IconName?) = match command {
    Reset => ("Reset", None)
    Cancel => ("Cancel", Some(X))
    Confirm => ("Ok", Some(Check))
  }
  let button = @ui.div()
    .id(label)
    .flex_row()
    .flex_none()
    .items_center()
    .justify_center()
    .h(if compact { 30.0 } else { 32.0 })
    .px(if compact { 9.0 } else { 16.0 })
    .gap(7.0)
    .border(1.0)
    .border_color(border)
    .rounded(6.0)
    .bg(if dark { @scene.rgb(0x171717U) } else { @scene.rgb(0xFFFFFFU) })
    .text_color(if dark { @scene.rgb(0xFAFAFAU) } else { foreground })
    .font_weight(500)
  if !compact && icon is Some(icon) {
    button.child(@icons.icon(icon).size(16.0)) |> ignore
  }
  button.child(label) |> ignore
  if enabled {
    control_style(button, dark)
    .cursor_pointer()
    .on_click(
      cx.listener((editor, _, window, cx) => editor.apply(command, window, cx)),
    )
  } else {
    button.opacity(0.48)
  }
}

///|
fn Editor::toolbar(
  self : Editor,
  width : Float,
  split : Bool,
  compact : Bool,
  cx : @ui.Context[Editor],
  window : @ui.Window,
) -> @ui.Div {
  let narrow = width < 360.0
  let toolbar = @ui.div()
    .w_full()
    .flex_none()
    .items_center()
    .gap(if split { 7.0 } else { 12.0 })
    .px(if narrow { 8.0 } else { 16.0 })
    .py(if compact || split { 8.0 } else { 12.0 })
    .border_b(1.0)
    .border_color(border)
  if split {
    toolbar.flex_col() |> ignore
    for row in 0..<2 {
      let group = @ui.div().flex_row().w_full().gap(10.0)
      for col in 0..<2 {
        group.child(
          self.fields[2 * row + col]
          .control(narrow, cx, window)
          .flex_1()
          .min_w(0.0),
        )
        |> ignore
      }
      toolbar.child(group) |> ignore
    }
  } else {
    toolbar.flex_row() |> ignore
    for i, field in self.fields {
      let w : Float = if i < 2 { 122.0 } else { 156.0 }
      toolbar.child(field.control(false, cx, window).w(w).min_w(0.0)) |> ignore
    }
    toolbar.child(@ui.div().flex_1()) |> ignore
    toolbar.child(button(Reset, cx, window.appearance() is Dark, compact~))
    |> ignore
  }
  toolbar
}

///|
impl @ui.Render for Editor with fn render(self, window, cx) {
  if self.saving {
    return status_view("Saving image...").track_focus(self.focus).into_any()
  }
  let (width, height) = window.viewport_size()
  let dark = window.appearance() is Dark
  let split = width < 720.0
  let compact = height < 400.0 || width < 360.0
  let valid = self.fields.all(field => field.valid)
  let footer = @ui.div()
    .flex_row()
    .items_center()
    .flex_none()
    .w_full()
    .h(if compact { 46.0 } else { 64.0 })
    .px(if compact { 8.0 } else { 16.0 })
    .gap(if compact { 6.0 } else { 16.0 })
  if split {
    footer.child(button(Reset, cx, dark, compact~)) |> ignore
  }
  footer
  .child(@ui.div().flex_1())
  .child(button(Cancel, cx, dark, compact~))
  .child(
    button(Confirm, cx, dark, compact~, enabled=valid && self.drag is None),
  )
  |> ignore
  let root = @ui.div()
    .id("basicrop")
    .track_focus(self.focus)
    .flex_col()
    .size_full()
    .overflow_hidden()
    .items_stretch()
    .bg(background)
    .text_color(foreground)
    .text_size(14.0)
    .line_height(19.0)
    .on_action(
      confirm,
      cx.handler((editor, window, cx) => editor.apply(Confirm, window, cx)),
    )
    .on_action(
      cancel,
      cx.handler((editor, window, cx) => editor.apply(Cancel, window, cx)),
    )
    .child(self.toolbar(width, split, compact, cx, window))
    .child(self.canvas(cx))
  let message = if !valid {
    Some("Use whole numbers for all four fields.")
  } else if self.error is Some(_) {
    self.error
  } else {
    window.image_error(self.preview)
  }
  if message is Some(message) {
    root.child(
      @ui.div()
      .w_full()
      .px(12.0)
      .py(4.0)
      .text_color(invalid)
      .truncate()
      .child(message),
    )
    |> ignore
  }
  root.child(footer).into_any()
}

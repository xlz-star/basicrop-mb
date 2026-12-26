///|
fn main {
  if @worker.serve(@app.register) {
    return
  }
  let mount = @app.from_cli()
  let app = @ui.App::new()
  if app.text_system().load_system_fonts() == 0 {
    println("Moonbow: 没有找到系统字体，文字不会显示")
  }
  let options = @host.WindowOptions::new(
    title="Basicrop",
    width=850.0,
    height=610.0,
    background=@app.background,
  )
  @host.run(app, options, mount)
}

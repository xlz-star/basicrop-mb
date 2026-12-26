///|
fn main {
  if @worker.serve(@app.register) {
    return
  }
  @host.run(@ui.App::new(), background=@app.background, @app.from_cli())
}

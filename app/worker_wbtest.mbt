///|
test "a failed save keeps the editor open and a retry uses the decoded pixels" {
  let input = temporary_output(".qoi")
  let folder = temporary_output("")
  let output = folder + "/out.png"
  let source = fixture(6, 4)
  @fs.write_file(input, @moonimage.encode(source.image, Qoi))
  @testing.run(t => {
    t.serve_workers(register, latency=30.0)
    start(t.window(), t.app(), {
      input,
      output,
      force: true,
      infer_format: false,
    })
    t.pump()
    t.expect_one(@testing.by_text("Loading image..."))
    t.pump(ms=50.0)
    // 解码之后删掉原文件，保存只能用工作端里的像素。
    @fs.remove_file(input)
    t.key_down("enter") |> ignore
    t.pump(ms=50.0)
    t.expect_one(@testing.by_text("Failed to save", exact=false))
    @fs.create_dir(folder)
    defer @fs.remove_dir(folder)
    t.key_down("enter") |> ignore
    t.pump(ms=50.0)
    defer @fs.remove_file(output)
    assert_eq(
      @crop.decode(@fs.read_file(output)).image.pixels,
      source.image.pixels,
    )
  })
}

///|
test "command line handles paths, flags and invalid arity" {
  guard parse_args(["a.b/六月.15.JPG"]) is Ok(Some(r)) else {
    fail("missing request")
  }
  assert_eq(r.output, "a.b/六月.15.cropped.JPG")
  guard parse_args(["--force", "a.b/image"]) is Ok(Some(r)) else {
    fail("missing request")
  }
  assert_eq(r.output, "a.b/image.cropped")
  assert_true(r.force && r.infer_format)
  guard parse_args(["--", "-f", "--help"]) is Ok(Some(r)) else {
    fail("missing paths")
  }
  assert_eq(r.input, "-f")
  assert_eq(r.output, "--help")
  assert_true(!r.force)
  assert_true(
    parse_args(["file", "-f", "out.png"]) is Ok(Some({ force: true, .. })),
  )
  assert_true(parse_args(["--help"]) is Ok(None))
  assert_true(parse_args(["-h"]) is Ok(None))
  assert_true(parse_args([]) is Err(_))
  assert_true(parse_args(["a", "b", "c"]) is Err(_))
}

///|
fn fixture(width : Int32, height : Int32) -> @crop.Source raise {
  let rgb = Bytes::makei(width * height * 3, i => (i % 251).to_byte())
  let image = @moonimage.Image::of(width, height, Rgb8, rgb)
  @crop.decode(@moonimage.encode(image, Qoi))
}

///|
fn temporary_output(suffix : String) -> String {
  "_build/basicrop-\{@hex.encode(@env.rand(12).unwrap())}\{suffix}"
}

///|
test "unchanged copies are skipped unless forced, including an extensionless source" {
  let source = fixture(3, 5)
  guard parse_args([temporary_output("")]) is Ok(Some(request)) else {
    fail("missing request")
  }
  let output = request.output
  @fs.write_file(output, b"existing", create_mode=CreateNew)
  defer @fs.remove_file(output)
  assert_false(request.save(source, source.bounds()))
  assert_eq(@fs.read_file(output), b"existing")
  let forced = { ..request, force: true, }
  assert_true(forced.save(source, source.bounds()))
  let actual = @crop.decode(@fs.read_file(output))
  assert_eq(actual.format, @moonimage.Format::Qoi)
  assert_eq(actual.image.pixels, source.image.pixels)
}

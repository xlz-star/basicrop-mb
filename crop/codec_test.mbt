///|
test "RGBA crop uses original channels and clips before allocating" {
  let original = @moonimage.Image::of(
    3,
    2,
    Rgba8,
    b"\x01\x02\x03\xff\x04\x05\x06\xff\x07\x08\x09\xff\x10\x20\x30\xff\xe0\x81\x11\x60\x01\xaf\xee\xff",
  )
  let source = @crop.decode(@moonimage.encode(original, Png))
  for file in ["nested.folder/a.b.PNG", "a.webp", "a.qoi"] {
    let encoded = source.encode(
      { x: 1, y: 1, width: 999, height: 7, },
      destination=file,
    )
    let result = @crop.decode(encoded)
    assert_eq(result.image.width, 2)
    assert_eq(result.image.height, 1)
    assert_eq(result.image.pixels, b"\xe0\x81\x11\x60\x01\xaf\xee\xff")
  }
  @test.assert_raise(() => source.encode({ x: 3, y: 0, width: 10, height: 4, }))
  @test.assert_raise(() => {
    source.encode(source.bounds(), destination="unknown.xyz")
  })
}

///|
test "destination selects the codec, including Netpbm variants and AVIF" {
  let image = @moonimage.Image::of(
    10,
    10,
    Rgb8,
    Bytes::makei(300, i => (i % 251).to_byte()),
  )
  let source = @crop.decode(@moonimage.encode(image, Bmp))
  let area : @crop.Rect = { x: 2, y: 2, width: 8, height: 8, }
  let formats : Array[@moonimage.Format] = [
    Avif,
    Bmp,
    Farbfeld,
    Gif,
    Hdr,
    Ico,
    Jpeg,
    Exr,
    Png,
    Pnm,
    Qoi,
    Tga,
    Tiff,
    Webp,
  ]
  for format in formats {
    let bytes = source.encode(area, destination="x.\{format.extension()}")
    let result = @crop.decode(bytes)
    assert_eq(result.format, format)
    assert_eq(result.image.width, 8)
    assert_eq(result.image.height, 8)
  }
  for
    (extension, magic) in [
      ("pbm", b"P4"),
      ("pgm", b"P5"),
      ("ppm", b"P6"),
      ("pam", b"P7"),
    ] {
    let bytes = source.encode(area, destination="x.\{extension}")
    assert_true(bytes.has_prefix(magic))
  }
}

///|
test "phone JPEG orientation is applied before cropping" {
  let image = @moonimage.Image::of(
    16,
    8,
    Gray8,
    Bytes::makei(128, i => if i % 16 < 8 { b'\x11' } else { b'\xee' }),
  )
  let jpg = @moonimage.encode(image, Jpeg)
  // APP1 仅含一条小端 EXIF 记录，方向值为 6。
  let bytes = Buffer()
  bytes.write_bytesview(jpg[:2])
  bytes.write_bytesview(
    b"\xff\xe1\x00\x22Exif\x00\x00II\x2a\x00\x08\x00\x00\x00\x01\x00\x12\x01\x03\x00\x01\x00\x00\x00\x06\x00\x00\x00\x00\x00\x00\x00",
  )
  bytes.write_bytesview(jpg[2:])
  let upright = @crop.decode(bytes.to_bytes())
  assert_true(upright.bounds() == @crop.Rect::full(8, 16))
  let encoded = upright.encode(
    { x: 0, y: 8, width: 8, height: 8, },
    destination="bottom.png",
  )
  assert_true(@crop.decode(encoded).image.pixel(0, 0).rgba8().0 > 230)
}

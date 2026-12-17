///|
/// 解码后的静态图使用非预乘 RGBA 像素。预览缩放不影响导出分辨率。
pub struct Source {
  image : @moonimage.Image
  format : @moonimage.Format
}

///|
pub fn decode(bytes : BytesView) -> Source raise @moonimage.Refused {
  let format = @moonimage.Format::of(bytes)
  let image = match format {
    // 先按相机记录的方向旋转一次，保证预览和导出方向一致。
    Jpeg => @jpeg.decode(bytes, orient=true).convert(Rgba8)
    _ => @moonimage.decode(bytes, format=Rgba8).to_straight()
  }
  { image, format, }
}

///|
pub fn Source::bounds(self : Source) -> Rect {
  Rect::full(self.image.width, self.image.height)
}

///|
/// 按文件名最后一个扩展名拆分，保留目录和隐藏文件名，后缀包含点号。
pub fn split_extension(path : String) -> (StringView, StringView) {
  let split = match path.rev_find(".") {
    Some(dot) if dot > 0 &&
      dot > path.rev_find("/").unwrap_or(-1) + 1 &&
      dot > path.rev_find("\\").unwrap_or(-1) + 1 => dot
    _ => path.length()
  }
  (path[:split], path[split:])
}

///|
pub(all) suberror CropError {
  EmptySelection
  UnsupportedExtension(String)
}

///|
fn output_format(extension : StringView) -> @moonimage.Format raise CropError {
  match extension {
    ".png" => Png
    ".jpg" | ".jpeg" | ".jpe" | ".jfif" => Jpeg
    ".bmp" => Bmp
    ".gif" => Gif
    ".ico" => Ico
    ".avif" => Avif
    ".webp" => Webp
    ".tif" | ".tiff" => Tiff
    ".tga" | ".targa" => Tga
    ".exr" => Exr
    ".hdr" | ".rgbe" => Hdr
    ".ff" | ".farbfeld" => Farbfeld
    ".pnm" | ".ppm" | ".pgm" | ".pam" | ".pbm" => Pnm
    ".qoi" => Qoi
    _ => raise UnsupportedExtension(extension.to_owned())
  }
}

///|
/// 按目标扩展名编码裁剪后的像素，目标未指定格式时沿用原图格式。
pub fn Source::encode(
  self : Source,
  rect : Rect,
  destination? : String,
) -> Bytes raise {
  let image = self.image
  guard rect.clip(image.width, image.height) is Some(area) else {
    raise EmptySelection
  }
  let extension = match destination {
    Some(path) => split_extension(path).1.to_lower()
    None => ""
  }
  let format = if extension.is_empty() {
    self.format
  } else {
    output_format(extension)
  }
  let cropped = if area == self.bounds() {
    image
  } else {
    image.crop(area.x, area.y, area.width, area.height)
  }
  match format {
    Avif =>
      @avif.encode_avif({
        width: area.width,
        height: area.height,
        data: cropped.pixels,
      })
    Pnm => {
      let kind : @pnm.Kind = match extension {
        ".pbm" => Bitmap
        ".pgm" => Gray
        ".ppm" => Rgb
        _ => Any
      }
      // Netpbm 会将彩色位图提升为 PGM。显式指定 .pbm 时先转换，确保每像素一位。
      let samples = if kind is Bitmap {
        cropped.convert(Gray8)
      } else {
        cropped
      }
      @pnm.encode(samples, options={ ..@pnm.EncodeOptions::default(), kind, })
    }
    _ => @moonimage.encode(cropped, format)
  }
}

// 从 b-fuze/basicrop 的 1222e83c 版移植，原作者 b-fuze，2025 年。
// MIT 许可证和署名见 LICENSE 与 NOTICE。

///|
let usage =
  #|USAGE
  #|    basicrop [-h|--help] [-f|--force] source-image [output-image]
  #|
  #|Drag on the image or enter X, Y, Width and Height in source pixels.
  #|Reset selects the whole image. Ok or Enter saves and exits. Cancel or
  #|Escape exits without saving. An unchanged selection is skipped unless
  #|-f or --force is used. By default, photo.jpg becomes photo.cropped.jpg.
  #|An explicit output extension selects the encoder.
  #|
  #|Formats: AVIF, BMP, farbfeld, GIF, HDR, ICO, JPEG, OpenEXR, PNG, PNM,
  #|QOI, TGA, TIFF and WebP. Animated inputs use the first frame.

///|
#derive(ToJson, FromJson)
priv struct Request {
  input : String
  output : String
  force : Bool
  infer_format : Bool
}

///|
fn parse_args(args : ArrayView[String]) -> Result[Request?, String] {
  let mut input = None
  let mut output = None
  let mut force = false
  let mut flags = true
  for arg in args {
    match arg {
      "-h" | "--help" if flags => return Ok(None)
      "-f" | "--force" if flags => force = true
      "--" if flags => flags = false
      _ if input is None => input = Some(arg)
      _ if output is None => output = Some(arg)
      _ => return Err("Encountered extra argument: \{arg}")
    }
  }
  guard input is Some(input) && !input.is_empty() else {
    return Err("No image path specified")
  }
  if output is Some(path) {
    guard !path.is_empty() else { return Err("Empty output path") }
    return Ok(Some({ input, output: path, force, infer_format: false, }))
  }
  let (stem, extension) = @crop.split_extension(input)
  Ok(
    Some({
      input,
      output: "\{stem}.cropped\{extension}",
      force,
      infer_format: extension.is_empty(),
    }),
  )
}

///|
fn Request::save(
  self : Request,
  source : @crop.Source,
  selection : @crop.Rect,
) -> Bool raise {
  if !self.force && selection == source.bounds() {
    return false
  }
  let destination = if self.infer_format { None } else { Some(self.output) }
  let encoded = source.encode(selection, destination?)
  @fs.write_file(self.output, encoded)
  true
}

///|
/// 启动桌面事件循环前先校验参数。
pub fn from_cli() -> (@ui.Window, @ui.App) -> Unit {
  let args = @env.args()
  let request = match parse_args(args[args.length().min(1):]) {
    Ok(Some(request)) => request
    Ok(None) => {
      eprintln(usage)
      @env.exit(0)
    }
    Err(message) => {
      eprintln("\{message}\n\{usage}")
      @env.exit(2)
    }
  }
  (window, app) => start_worker(window, app, request)
}

///|
/// 原图像素矩形，右边界和下边界不包含在内。
#derive(Eq, Debug)
pub(all) struct Rect {
  x : Int32
  y : Int32
  width : Int32
  height : Int32
}

///|
pub fn Rect::full(width : Int32, height : Int32) -> Rect {
  { x: 0, y: 0, width, height, }
}

///|
/// 先与图像求交集。坐标和尺寸均可独立输入，用宽整数相加以免溢出。
pub fn Rect::clip(self : Rect, width : Int32, height : Int32) -> Rect? {
  let x = self.x.max(0)
  let y = self.y.max(0)
  let right = (self.x.to_int64() + self.width.to_int64()).min(width.to_int64())
  let bottom = (self.y.to_int64() + self.height.to_int64()).min(
    height.to_int64(),
  )
  guard right > x.to_int64() && bottom > y.to_int64() else { return None }
  Some({ x, y, width: right.to_int() - x, height: bottom.to_int() - y, })
}

///|
/// 将显示坐标映射到像素边界。指针和图像边界需使用同一种坐标单位。
pub fn pixel_edge(
  position : Float,
  origin : Float,
  extent : Float,
  pixels : Int32,
) -> Int32 {
  guard extent > 0.0 && pixels > 0 else { return 0 }
  let t = ((position - origin) / extent).clamp(min=0.0, max=1.0)
  (t * Float::from_int(pixels)).round().to_int()
}

///|
/// 允许反向拖动，忽略原图左侧和上方的部分。
pub fn Rect::between(start : (Int32, Int32), end : (Int32, Int32)) -> Rect? {
  let x = start.0.min(end.0).max(0)
  let y = start.1.min(end.1).max(0)
  let right = start.0.max(end.0)
  let bottom = start.1.max(end.1)
  guard right > x && bottom > y else { return None }
  Some({ x, y, width: right - x, height: bottom - y, })
}

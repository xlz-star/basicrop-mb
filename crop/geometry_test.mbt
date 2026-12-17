///|
test "intersection is clipped, never wrapped or padded" {
  let partly : @crop.Rect = { x: -3, y: 1, width: 7, height: 9, }
  assert_true(partly.clip(8, 5) == Some({ x: 0, y: 1, width: 4, height: 4, }))
  let huge : @crop.Rect = {
    x: 10,
    y: 15,
    width: 2147483647,
    height: 2147483647,
  }
  assert_true(huge.clip(15, 20) == Some({ x: 10, y: 15, width: 5, height: 5, }))
  assert_true(huge.clip(10, 20) is None)
  assert_true(@crop.Rect::full(0, 3).clip(8, 5) is None)
}

///|
test "logical and device pixels give the same reverse selection from letterboxing" {
  for scale in [1.0F, 1.25F, 2.0F, 3.0F] {
    let x = @crop.pixel_edge(172.5 * scale, 47.5 * scale, 500.0 * scale, 6000)
    let y = @crop.pixel_edge(30.0 * scale, 80.0 * scale, 400.0 * scale, 4800)
    let end = @crop.pixel_edge(999.0 * scale, 47.5 * scale, 500.0 * scale, 6000)
    let rect = @crop.Rect::between((end, 3200), (x, y))
    assert_true(rect == Some({ x: 1500, y: 0, width: 4500, height: 3200, }))
  }
  assert_true(
    @crop.Rect::between((-2147483648, -8), (2, 1)) ==
    Some(@crop.Rect::full(2, 1)),
  )
  assert_true(@crop.Rect::between((4, 5), (1, 5)) is None)
}

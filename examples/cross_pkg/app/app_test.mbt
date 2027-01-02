///|
test "cross_pkg app consumes .gmbti contracts and plugin macros" {
  let style = @cross_pkg_app.make_card()
  assert_eq(style.gap, 8)
  assert_eq(style.tint, 7)
  assert_eq(@cross_pkg_app.first_num(), Some(10))
  assert_eq(@cross_pkg_app.bump_opt(), Some(42))
  assert_eq(@cross_pkg_app.joined_tuple(), (7, true, "ok", 9))
  assert_eq(@cross_pkg_app.patched_row(), (Some(2), Some("ada")))
  let r = @cross_pkg_app.user_route(42, "hello")
  assert_eq(r.pattern, "/users/:uid/posts/:slug")
  assert_eq(r.params, ["42", "hello"])
  assert_eq(@cross_pkg_app.timeout_ms(), 5000L)
}

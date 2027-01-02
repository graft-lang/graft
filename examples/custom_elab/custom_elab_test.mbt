///|
test "custom_elab: in-process graft/vm term_elab expands @http.route and @units.dur!" {
  let ctx =
    #|#derive(Eq, Debug)
    #|pub(all) struct RouteSpec {
    #|  pattern : String
    #|  params : Array[String]
    #|}
  let src =
    #|pub fn post_route(id : Int32, slug : String) -> RouteSpec {
    #|  @http.route$"/users/\{id}/posts/\{slug}"
    #|}
    #|
    #|pub fn request_timeout_ms() -> Int64 {
    #|  @units.dur!(5, "s") + @units.dur!(250, "ms")
    #|}
    #|
    #|pub fn idle_ttl_ms() -> Int64 {
    #|  @units.dur!(2, "m")
    #|}
  let expander = @graft_custom_elab.build_my_vm_expander()
  let elab = @elab.elaborate_gmbt_package(
    pkg_name="acme/custom_demo",
    files=[("demo.gmbt", src)],
    sibling_mbt=[("types.mbt", ctx)],
    macro_expander=expander,
  )
  assert_eq(elab.diagnostics, [])
  let lowered = @lower.lower_gmbt_package(elab)
  assert_eq(lowered.files.length(), 1)
  let code = lowered.files[0].code
  @quote.validate_items(code)
  assert_true(code.contains("pattern: \"/users/:id/posts/:slug\""))
  assert_true(
    code.contains("params: [id.to_string(), slug]") ||
    code.contains("params: [(id).to_string(), slug]"),
  )
  assert_true(code.contains("5250L") || code.contains("5000L + 250L"))
  assert_true(code.contains("120000L"))

  // Verify compile-time validation rejects bad route without leading '/'
  let bad_route_elab = @elab.elaborate_gmbt_package(
    pkg_name="acme/custom_demo",
    files=[
      (
        "bad_route.gmbt", "pub fn bad() -> RouteSpec { @http.route$\"users/list\" }",
      ),
    ],
    sibling_mbt=[("types.mbt", ctx)],
    macro_expander=expander,
  )
  assert_true(
    bad_route_elab.diagnostics.any(fn(d) {
      d.message.contains("start with '/'")
    }),
  )

  // Verify compile-time validation rejects unknown unit
  let bad_unit_elab = @elab.elaborate_gmbt_package(
    pkg_name="acme/custom_demo",
    files=[
      (
        "bad_unit.gmbt", "pub fn bad() -> Int64 { @units.dur!(3, \"lightyears\") }",
      ),
    ],
    macro_expander=expander,
  )
  assert_true(
    bad_unit_elab.diagnostics.any(fn(d) { d.message.contains("lightyears") }),
  )
}

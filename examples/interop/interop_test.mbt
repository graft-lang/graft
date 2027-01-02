///|
test "interop: plain .mbt types and .gmbt extensions interoperate" {
  // #@soa.soa over Meter = Double from types.mbt
  let samples = @graft_interop.SampleSoA::new(4, { dist: 0.0, amp: 0.0, })
  samples.push({ dist: 1.5, amp: 0.25, })
  samples.push({ dist: 3.0, amp: 0.75, })
  assert_eq(samples.length(), 2)
  assert_eq([samples.dist[0], samples.dist[1]], [1.5, 3.0])
  assert_eq(samples.get(1), Some({ dist: 3.0, amp: 0.75, }))

  // using/given + .Loud + Int32->Int64 coercion against types.mbt Signal/Config/Tone
  let cfg : @graft_interop.Config = { gain: 5, floor: 10L, }
  let sig = @graft_interop.make_signal(32, cfg)
  assert_eq(sig, { tone: Loud, level: 32L, gain: 5, })
  assert_eq(@graft_interop.demo_default_signal(32), sig)
  assert_eq(@graft_interop.apply_floor(6, cfg), 16L)

  // Compile-time validated @fmt.format! over Signal fields
  assert_eq(@graft_interop.format_signal(sig), "tone=loud lvl=20")
}

///|
/// Plain MoonBit module defining shared domain types and helpers consumed by `extend.gmbt`.
pub type Meter = Double

///|
#derive(Eq, Debug)
pub(all) enum Tone {
  Quiet
  Loud
}

///|
#derive(Eq, Debug)
pub(all) struct Config {
  gain : Int32
  floor : Int64
}

///|
#derive(Eq, Debug)
pub(all) struct Signal {
  tone : Tone
  level : Int64
  gain : Int32
}

///|
pub fn apply_floor(delta : Int32, cfg : Config) -> Int64 {
  cfg.floor + delta.to_int64()
}

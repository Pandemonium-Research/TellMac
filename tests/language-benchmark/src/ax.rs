#[link(name = "ApplicationServices", kind = "framework")]
extern "C" { fn AXIsProcessTrusted() -> u8; }
fn main(){ println!("{}", unsafe { AXIsProcessTrusted() } != 0); }

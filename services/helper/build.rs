fn main() {
    let version = std::env::var("TOKEN").unwrap_or_default();
    let extra_tokens = std::env::var("EXTRA_TOKENS").unwrap_or_default();
    println!("cargo:rustc-env=TOKEN={}", version);
    println!("cargo:rustc-env=EXTRA_TOKENS={}", extra_tokens);
    println!("cargo:rerun-if-env-changed=TOKEN");
    println!("cargo:rerun-if-env-changed=EXTRA_TOKENS");
}

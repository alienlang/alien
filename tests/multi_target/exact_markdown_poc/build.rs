// Target-conditioned link directives for embedding libexact_md_alien.a in Rust.
fn main() {
    if let Ok(dir) = std::env::var("EXACT_MD_ALIEN_LIB_DIR") {
        println!("cargo:rustc-link-search=native={dir}");
    }
    println!("cargo:rustc-link-lib=static=exact_md_alien");
    #[cfg(target_os = "linux")]
    {
        println!("cargo:rustc-link-lib=pthread");
    }
    #[cfg(target_os = "windows")]
    {
        println!("cargo:rustc-link-lib=kernel32");
        println!("cargo:rustc-link-lib=ws2_32");
        println!("cargo:rustc-link-lib=bcrypt");
    }
}

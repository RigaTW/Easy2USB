fn main() {
    #[cfg(windows)]
    {
        let mut res = winres::WindowsResource::new();
        res.set_icon("assets/icon.ico");
        res.set_manifest_file("assets/app.manifest");
        res.set("ProductName", "Easy2USB");
        res.set("FileDescription", "Easy2USB");
        res.set("LegalCopyright", "MIT License");
        res.compile().expect("failed to compile Windows resources");
    }
}

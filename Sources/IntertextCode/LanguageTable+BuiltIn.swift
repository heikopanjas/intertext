extension LanguageTable {
    /// Common languages, with the identifiers language servers use.
    public static let builtInLanguages: [CodeLanguage] = {
        let slashes = CommentSyntax(prefix: "//")
        let hash = CommentSyntax(prefix: "#")
        let dashes = CommentSyntax(prefix: "--")
        let markup = CommentSyntax(prefix: "<!--", suffix: "-->")
        return [
            CodeLanguage(id: "c", extensions: ["c", "h"], comment: slashes),
            CodeLanguage(id: "cpp", extensions: ["cc", "cpp", "cxx", "hh", "hpp", "hxx"], comment: slashes),
            CodeLanguage(id: "csharp", extensions: ["cs"], comment: slashes),
            CodeLanguage(id: "dart", extensions: ["dart"], comment: slashes),
            CodeLanguage(id: "fsharp", extensions: ["fs", "fsi", "fsx"], comment: slashes),
            CodeLanguage(id: "go", extensions: ["go"], comment: slashes),
            CodeLanguage(id: "groovy", extensions: ["groovy", "gradle"], comment: slashes),
            CodeLanguage(id: "java", extensions: ["java"], comment: slashes),
            CodeLanguage(id: "javascript", extensions: ["js", "mjs", "cjs"], comment: slashes),
            CodeLanguage(id: "javascriptreact", extensions: ["jsx"], comment: slashes),
            CodeLanguage(id: "kotlin", extensions: ["kt", "kts"], comment: slashes),
            CodeLanguage(id: "less", extensions: ["less"], comment: slashes),
            CodeLanguage(id: "objective-c", extensions: ["m"], comment: slashes),
            CodeLanguage(id: "objective-cpp", extensions: ["mm"], comment: slashes),
            CodeLanguage(id: "php", extensions: ["php"], comment: slashes, allowsNewMarkers: false),
            CodeLanguage(id: "rust", extensions: ["rs"], comment: slashes),
            CodeLanguage(id: "scala", extensions: ["scala", "sc"], comment: slashes),
            CodeLanguage(id: "scss", extensions: ["scss"], comment: slashes),
            CodeLanguage(id: "swift", extensions: ["swift"], comment: slashes, firstLinePrefixes: ["//swift-tools-version"]),
            CodeLanguage(id: "typescript", extensions: ["ts", "mts", "cts"], comment: slashes),
            CodeLanguage(id: "typescriptreact", extensions: ["tsx"], comment: slashes),
            CodeLanguage(id: "zig", extensions: ["zig"], comment: slashes),
            CodeLanguage(id: "coffeescript", extensions: ["coffee"], comment: hash),
            CodeLanguage(id: "dockerfile", extensions: ["dockerfile"], fileNames: ["Dockerfile"], comment: hash, firstLinePrefixes: ["#syntax=", "#escape=", "#check="]),
            CodeLanguage(id: "elixir", extensions: ["ex", "exs"], comment: hash),
            CodeLanguage(id: "julia", extensions: ["jl"], comment: hash),
            CodeLanguage(id: "makefile", extensions: ["mk"], fileNames: ["Makefile", "GNUmakefile", "makefile"], comment: hash),
            CodeLanguage(id: "nim", extensions: ["nim"], comment: hash),
            CodeLanguage(id: "perl", extensions: ["pl", "pm"], comment: hash),
            CodeLanguage(id: "powershell", extensions: ["ps1", "psm1"], comment: hash),
            CodeLanguage(id: "python", extensions: ["py", "pyi"], comment: hash),
            CodeLanguage(id: "r", extensions: ["r"], comment: hash),
            CodeLanguage(id: "ruby", extensions: ["rb"], fileNames: ["Gemfile", "Rakefile"], comment: hash),
            CodeLanguage(id: "shellscript", extensions: ["sh", "bash", "zsh"], comment: hash),
            CodeLanguage(id: "toml", extensions: ["toml"], comment: hash),
            CodeLanguage(id: "yaml", extensions: ["yaml", "yml"], comment: hash),
            CodeLanguage(id: "elm", extensions: ["elm"], comment: dashes),
            CodeLanguage(id: "haskell", extensions: ["hs"], comment: dashes),
            CodeLanguage(id: "lua", extensions: ["lua"], comment: dashes),
            CodeLanguage(id: "sql", extensions: ["sql"], comment: dashes),
            CodeLanguage(id: "clojure", extensions: ["clj", "cljs", "cljc", "edn"], comment: CommentSyntax(prefix: ";")),
            CodeLanguage(id: "erlang", extensions: ["erl", "hrl"], comment: CommentSyntax(prefix: "%")),
            CodeLanguage(id: "latex", extensions: ["tex"], comment: CommentSyntax(prefix: "%"), firstLinePrefixes: ["%&"]),
            CodeLanguage(id: "vb", extensions: ["vb"], comment: CommentSyntax(prefix: "'")),
            CodeLanguage(id: "css", extensions: ["css"], comment: CommentSyntax(prefix: "/*", suffix: "*/")),
            CodeLanguage(id: "ocaml", extensions: ["ml", "mli"], comment: CommentSyntax(prefix: "(*", suffix: "*)")),
            CodeLanguage(id: "html", extensions: ["html", "htm"], comment: markup),
            CodeLanguage(id: "xml", extensions: ["xml"], comment: markup),
            CodeLanguage(id: "json", extensions: ["json"])
        ]
    }()
}

# 04c-languages: one function, thirteen versions, one package

`polyglot.apk` contains the same small program in thirteen versions: search the longest Collatz
chain that starts below 30,000. The activity runs every version ten times in the same process and
prints the first time (with the loading of the library or the start of the interpreter), the best
time, and what the version adds to the package. No Gradle: `build.sh` has one function for each
language, and each one calls the compiler of this language as its own build tool would.

    make            fetch the small run-time libraries (once), compile, sign
    make check      install, run, compare the results, uninstall
    ONLY="c rust" ./build.sh       build these languages only (Java is always there)

    language            result     first ms      best ms       KB
    Java                26623 (307)     81.0         12.7      0.6
    Kotlin              26623 (307)     43.8         13.7      1.9
    Clojure             26623 (307)    507.4         69.9   1161.8
    C                   26623 (307)      5.1          3.9      3.8
    C++                 26623 (307)      7.9          4.3      4.0
    Rust                26623 (307)     11.0          7.2      3.9
    Go                  26623 (307)     11.0          7.0   1235.6
    Pascal              26623 (307)     13.4         12.6     31.4
    Nim                 26623 (307)     11.6          9.8     31.1
    Lua                 26623 (307)     92.4         61.5    273.7
    JS QuickJS          26623 (307)    212.2        138.5   1082.8
    JS WebView          26623 (307)    697.3          9.7      0.3
    Python              26623 (307)    287.5        200.6   6041.1

`lang/longest.sh` does the same calculation in shell, outside of the application. On the same device, mksh needs about 6 seconds
for a limit of 3,000 instead of 30,000.

These figures come from a virtual device on a loaded machine. Compare ratios. The program is a loop
on integers: it says nothing about memory, strings, or the user interface.

## What is compiled here

| Way | Languages | Tools |
|:--|:--|:--|
| DEX | Java, Kotlin, Clojure | `javac`, `kotlinc`, the compiler of Clojure, then R8 or D8 |
| ELF and JNI | C, C++, Rust, Go, Pascal, Nim | NDK clang; `rustc`, `go`, `fpc`, `nim`, all linked by the NDK |
| Interpreter | Lua, JavaScript, Python | sources of Lua and QuickJS; the official CPython for Android |
| Web view | JavaScript | nothing: the engine of the device |

A language whose compiler is missing is skipped, and `build.sh` says which ones. `rustc`, `go` and
`fpc` come from this machine; the other tools are fetched by `fetch.sh` with fixed versions
and SHA-256 sums. Limits of this build:

- Rust is compiled without its standard library (`no_std`): the distribution of the machine has no
  `std` for Android. With `rustup target add x86_64-linux-android`, `cargo ndk` builds a normal crate.
- Pascal: the run-time library is compiled from the sources of FPC 3.2.2, and we link it ourselves,
  because the script of the compiler produces segments aligned on 4 KB.
- For ARM64: `ABI=aarch64 ./fetch.sh`, then `./build.sh aarch64`. Rust and Pascal are skipped if their
  compilers cannot produce this target. The result was compiled, not executed.

Swift, Zig, D, C#, Scala, Dart and the others of the chapter are described there, not compiled here;
`../04d-flutter` builds a Dart application.

## Files

| File | Content |
|:--|:--|
| `lang/` | the program, one file for each language |
| `glue/` | C code that starts an interpreter: Lua, QuickJS, Python |
| `src/` | `Natives.java` (declarations), `MainActivity.java` (measures, web view) |
| `fetch.sh`, `build.sh` | downloads with checksums; one function for each language |
| `test.sh` | alignment of the libraries, equality of the thirteen results |

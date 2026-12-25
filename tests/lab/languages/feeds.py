# Latest releases from the Atom feeds of GitHub (no API key, no personal data).
import urllib.request,re,sys,concurrent.futures as f,html
repos="""JetBrains/kotlin JetBrains/compose-multiplatform rust-lang/rust golang/go golang/mobile fyne-io/fyne gioui/gio swiftlang/swift finagolfin/swift-android-sdk
jmpessoa/lazandroidmodulewizard python/cpython chaquo/chaquopy kivy/kivy kivy/buildozer kivy/python-for-android beeware/briefcase beeware/toga kivy/pyjnius
facebook/react-native facebook/hermes NativeScript/NativeScript apache/cordova-android ionic-team/capacitor ionic-team/ionic-framework expo/expo lynx-family/lynx
flutter/flutter dart-lang/sdk dotnet/android dotnet/maui dotnet/runtime AvaloniaUI/Avalonia unoplatform/uno slint-ui/slint coronalabs/corona love2d/love love2d/love-android
godotengine/godot HaxeFoundation/haxe openfl/openfl scala/scala3 scala/scala apache/groovy clojure/clojure ruboto/ruboto NativePHP/mobile-air AnywhereSoftware/B4A
mit-cml/appinventor-sources processing/processing-android nim-lang/Nim ziglang/zig ldc-developers/ldc vlang/v elixir-desktop/desktop elixir-desktop/android-example termux/termux-app termux/termux-packages
mozilla/uniffi-rs dropbox/djinni cross-language-cpp/djinni-generator tauri-apps/tauri rust-mobile/android-activity rust-mobile/ndk rust-mobile/cargo-apk jni-rs/jni-rs bbqsrc/cargo-ndk DioxusLabs/dioxus
emilk/egui makepad/makepad qt/qtbase ultralight-ux/AppCore bytecodealliance/wasmtime dylibso/chicory quickjs-ng/quickjs lua/lua libsdl-org/SDL raysan5/raylib axmolengine/axmol cocos/cocos-engine libgdx/libgdx defold/defold
mono/mono xamarin/xamarin-android iterative/x flutter/engine flutter/gallery toyota-connected/ivi-homescreen sony/flutter-elinux ardera/flutter-pi google/play-services GoogleChromeLabs/bubblewrap
tencent/ovCompose ggerganov/x VoltBuilder/x sourcegit/x mobile-dev-inc/x Kotlin/kotlin-native JetBrains/intellij-community janet-lang/janet ashinn/chibi-scheme fjoppe/x hoijui/x AdaCore/x perl/perl5 rnpgp/x frida/x pyside/pyside-setup
crystal-lang/crystal JuliaLang/julia ocaml/ocaml ghc/ghc fable-compiler/Fable dotnet/fsharp fsprojects/Avalonia.FuncUI fabulous-dev/Fabulous neutralinojs/neutralinojs quasarframework/quasar framework7io/framework7 valdi-mobile/valdi Snapchat/Valdi""".split()
def g(r):
    out=[]
    for kind in("releases","tags"):
        try:
            d=urllib.request.urlopen(urllib.request.Request(f"https://github.com/{r}/{kind}.atom",headers={"User-Agent":"curl/8"}),timeout=25).read().decode()
        except Exception as e: out.append(f"{kind}:ERR {e}"); continue
        en=re.findall(r"<entry>.*?</entry>",d,re.S)[:3 if kind=='releases' else 2]
        out.append(kind+": "+" | ".join(html.unescape(re.search(r"<title>(.*?)</title>",e,re.S).group(1))[:50]+" "+re.search(r"<updated>(.{10})",e).group(1) for e in en))
        if en: break
    return r,"  ".join(out)
with f.ThreadPoolExecutor(6) as ex:
    for r,o in ex.map(g,[r for r in repos if not r.endswith('/x')]): print(r,"::",o)

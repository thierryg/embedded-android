# Stable versions and dates from package registries.
import urllib.request,json,re,concurrent.futures as f
def get(u):
    return urllib.request.urlopen(urllib.request.Request(u,headers={"User-Agent":"curl/8"}),timeout=30).read().decode()
def npm(p):
    j=json.loads(get("https://registry.npmjs.org/"+p.replace("/","%2f"))); v=j["dist-tags"]["latest"]; return v,j["time"][v][:10],j.get("license")
def pypi(p):
    j=json.loads(get(f"https://pypi.org/pypi/{p}/json")); return j["info"]["version"],j["urls"][0]["upload_time"][:10],(j["info"].get("license_expression") or (j["info"]["license"] or "")[:30])
def mvn(p,base="https://repo1.maven.org/maven2/"):
    t=get(base+p+"/maven-metadata.xml"); return re.search("<release>(.*?)<",t).group(1),re.search("<lastUpdated>(.{8})",t).group(1),[v for v in re.findall("<version>(.*?)<",t) if not re.search("[a-zA-Z]",v)][-3:]
def crate(p):
    j=json.loads(get("https://crates.io/api/v1/crates/"+p)); return j["crate"]["max_stable_version"],j["crate"]["updated_at"][:10],j["versions"][0]["license"]
G="https://dl.google.com/dl/android/maven2/"
J=[]
for p in "react-native hermes-compiler @nativescript/core @nativescript/android cordova-android cordova @capacitor/core @capacitor/android @ionic/core expo @lynx-js/react @bubblewrap/cli @tauri-apps/cli quasar @use-gesture/react".split(): J.append((npm,p))
for p in "kivy buildozer python-for-android briefcase toga toga-android pyjnius PySide6 flet chaquopy rubicon-java kivymd".split(): J.append((pypi,p))
for p in "org/jetbrains/kotlin/kotlin-stdlib org/jetbrains/compose/compose-gradle-plugin org/scala-lang/scala3-library_3 org/scala-lang/scala-library org/apache/groovy/groovy org/clojure/clojure org/jruby/jruby org/jruby/jruby-core com/facebook/react/react-android com/facebook/hermes/hermes-android com/facebook/react/hermes-android com/dylibso/chicory/runtime app/cash/quickjs/quickjs-android app/cash/zipline/zipline-android party/iroh/iroh org/luaj/luaj-jse io/ktor/ktor-client-core com/badlogicgames/gdx/gdx org/scala-native/scala-native-cli_3".split(): J.append((mvn,p))
for p in "uniffi jni ndk android-activity slint egui tauri dioxus cargo-ndk winit wgpu bevy makepad-widgets".split(): J.append((crate,p))
g=lambda p:mvn(p,G)
for p in "androidx/javascriptengine/javascriptengine androidx/compose/ui/ui androidx/webkit/webkit androidx/benchmark/benchmark-macro com/google/androidbrowserhelper/androidbrowserhelper androidx/browser/browser com/android/tools/build/gradle".split(): J.append((g,p))
def run(x):
    try: return x[1],x[0](x[1])
    except Exception as e: return x[1],repr(e)[:90]
with f.ThreadPoolExecutor(8) as ex:
    for a,b in ex.map(run,J): print(a,"::",b)
j=json.loads(get("https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json"))
for ch in("stable","beta"):
    r=[x for x in j["releases"] if x["channel"]==ch][:3]; print("flutter",ch,[(x["version"],x["release_date"][:10],x["dart_sdk_version"],x["hash"],x["archive"]) for x in r])
z=json.loads(get("https://ziglang.org/download/index.json")); print("zig",[(k,v.get("date")) for k,v in z.items()][:4], z[[k for k in z if k!="master"][0]].get("x86_64-linux"))

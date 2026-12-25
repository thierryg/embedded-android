# Kotlin in Android {#ch-kotlin}

Most new code of applications, and a third of `frameworks/base`, is written in Kotlin. For the
device it does not exist: ART executes DEX, and nothing in the runtime knows the language. This chapter explains
where Kotlin is in the platform and where it is not, what its compiler generates, how a
coroutine works on top of a `Looper`, and what the language costs compared with Java, with measurements.
The syntax is in [appendix E](#app-java); the other languages are in [the chapter on languages](#ch-languages).

## Role and history {#sec-kotlin-role}

[Kotlin]{.idx} is a language with static types, created by JetBrains, that compiles to the class files of Java. It
was made to live in the same program as Java: both can be mixed in one module, file by file.

| Date | Event |
|:---------------|:-----------------------------------------------------------------------------|
| 2011 | JetBrains announces the language [@kt-2017] |
| February 2016 | Kotlin 1.0: the language and the class files become stable [@kt-10] |
| May 17, 2017 | Google announces the support of Kotlin for Android [@kt-2017] |
| May 7, 2019 | "Kotlin-first": new Jetpack interfaces are offered first in Kotlin [@kt-2019] |
| July 2021 | Jetpack Compose 1.0, a user interface toolkit that exists only for Kotlin [@kt-compose] |
| May 2024 | Kotlin 2.0: the compiler K2 is stable; the Compose compiler joins the Kotlin repository [@kt-20] |
| December 2026 | Kotlin 2.5.0 is the current release [@kt-releases] |

: Kotlin and Android {#tbl-kotlin-history}

"First" does not mean "only". The public API of Android is still described by class files, and Java programs can use all
of it. Libraries that need a compiler plugin or suspend functions, such as Compose, are out of the reach of Java.

### In the platform {#sec-kotlin-platform}

We counted the source files of the branch `android17-qpr2-release`, without the tests:

| Part | Java | Kotlin | Kotlin % |
|:---------------------------------------------|---------:|---------:|---------:|
| `frameworks/base`, everything | 13,301 | 7,142 | 35 |
| ... `packages/SystemUI` | 1,177 | 5,595 | 83 |
| ... `libs/WindowManager` | 568 | 487 | 46 |
| ... `core` (the API: `Activity`, `View`...) | 5,081 | 0 | 0 |
| ... `services` (`system_server`) | 3,822 | 71 | 2 |
| `packages/apps/Launcher3` | 652 | 944 | 59 |
| `packages/apps/Settings` | 2,852 | 1,607 | 36 |
| `packages/modules/Permission` | 479 | 416 | 46 |
| `packages/modules/Bluetooth` | 450 | 276 | 38 |
| `packages/modules/Wifi` | 618 | 0 | 0 |
| `libcore` | 2,951 | 0 | 0 |

: Files in Java and in Kotlin, December 2026 {#tbl-kotlin-counts}

The limit is clear: Kotlin is in the *applications* of the platform, the ones with a user interface most of all. It is absent from the classes
that every process loads. There is a technical reason. A Kotlin program needs a library, `kotlin-stdlib`.
In an application, this library is in the APK, in the version that the application chose. If the framework carried its own copy
in the [boot class path]{.idx}, the class loader of each application would find that one *first*, because a class loader
asks its parent before it looks in its own files ([chapter 27](#ch-art)), and the application would run with a library that it did not choose.

We looked for the name of the library in the 52 files of `BOOTCLASSPATH` of the device: it is in none of them. The 71 files
of `system_server` show how to work around the problem. They are all in one place,
`frameworks/base/services/permission`, the service that decides on permissions. Its `Android.bp` says:

```
java_library {
    name: "services.permission-pre-jarjar",
    static_libs: ["kotlin-stdlib", "kotlin-stdlib-jdk7"],
    kotlincflags: [
        "-Xjvm-default=all",
        "-Xno-call-assertions",
        "-Xno-param-assertions",
        "-Xno-receiver-assertions",
    ],
    ...
}
java_library {
    name: "services.permission",
    static_libs: ["services.permission-pre-jarjar"],
    jarjar_rules: "jarjar-rules.txt",
}
```

The library is copied into the module, then [jarjar]{.idx} renames it: the only rule of `jarjar-rules.txt` is
`rule kotlin.** com.android.server.permission.jarjar.@0`. No other class can meet it by accident. A
shrinker then removes what is not used (`services/proguard_permission.flags`). The result in `services.jar`, of 20,000 classes:

```console
$ dexdump /system/framework/services.jar | grep -c "Class descriptor.*jarjar/kotlin/"
103
```

SystemUI, an application, has no such constraint: 40,305 classes, of which 4,995 come from
Compose, 295 from the Kotlin library, and 454 from the libraries `kotlinx`.

::: {.history title="From the 2014 course"}
The course presented one language for applications, Java, and one for speed, C. Kotlin 1.0 did not exist. Java is not deprecated: the framework,
the core libraries, and most of `system_server` are written in it, and a platform developer reads both every day.
:::

## From the source to DEX {#sec-kotlin-compiler}

![A module with both languages](figures/ch04e-build.pdf){#fig-kotlin-build width=78%}

The order in [the figure](#fig-kotlin-build) is what makes the mix possible. `kotlinc` runs first and reads the `.java` files too, to know their
classes, but generates nothing for them. `javac` runs second with the result of `kotlinc` in its class path. Each language
can therefore call the other in the same module. Gradle, Soong, and the script `build.sh` of the example `04e-kotlin` all work in this order.

The compiler has two halves. The [front end]{.idx key="Kotlin!K2 compiler"} resolves names, infers types, and checks nulls; "K2" is the name of the one
that Kotlin 2.0 made the default. The back end works on an intermediate form common to all targets, then generates class files here,
or JavaScript, WebAssembly, or native code for the multiplatform projects ([cross-device frameworks](#ch-cross-platform)).

**The metadata.** Class files cannot express everything that Kotlin knows: nullability, default arguments, properties, `internal`. The compiler writes
it in an annotation, [`@Metadata`]{.idx key="Kotlin!metadata"}, on each class: a version (`mv = 2.5.0` in our files) and a binary description.
Only the Kotlin compiler and the reflection library read it. The JVM and ART ignore it, and R8 removes
it: `dexdump -a` finds 1,904 of these annotations in our program after D8, and none after R8. Remember that when an application that uses
`kotlin-reflect` works in debug and fails in release.

**Compiler plugins** change the program during the compilation. Three matter for Android: Compose ([below](#sec-kotlin-compose)), *serialization*, which
generates the reading and writing of JSON, and *parcelize*, which writes the code of a `Parcelable` from one annotation.

**Annotation processors** only add new files. [Kapt]{.idx key="Kotlin!kapt"} runs the processors made for Java: it first generates a Java skeleton of each Kotlin class, so
that they have something to read, which costs time. [KSP]{.idx key="Kotlin!KSP"} gives the processors a direct view of the Kotlin declarations
[@kt-ksp]. SystemUI uses Dagger with `enable_ksp: true` in its `Android.bp`.

**D8 and R8** treat these class files like those of Java, and the libraries with them. This is
where the size is decided. The two halves of our benchmark do the same work in each language:

| Program | D8 | Methods | R8 | Methods |
|:-----------------------------------|------------:|---------:|----------:|--------:|
| Java half | 6,936 | 69 | 4,400 | 41 |
| Kotlin half, with `kotlin-stdlib` | 2,310,416 | 13,027 | 5,888 | 55 |
| Whole example, with coroutines | 3,459,780 | 18,631 | 183,652 | 1,170 |

: Size of `classes.dex` in bytes, and methods referenced {#tbl-kotlin-size}

A program in Kotlin without a shrinker carries the whole library, 2.3 MB. With R8 the difference between the languages is
1.5 KB on this program. The coroutines cost about 180 KB, because their parts refer to each other. In a platform image, set `optimize` for each
application in Kotlin.

## What the compiler generates {#sec-kotlin-constructs}

The best way to understand Kotlin, when you know Java, is to read its class files. Here is one example of each construction:

```{.kotlin include="04e-kotlin/src/org/example/kt/Constructs.kt" snippet="constructs"}
```

The functions outside of a class go in a class named after the file. `show.sh` prints it with `javap` (shortened here):

```console
$ ./show.sh ConstructsKt
public final class org.example.kt.ConstructsKt {
  public static final java.lang.String shout(java.lang.String);
  public static final java.lang.String connect(java.lang.String, int, boolean);
  public static java.lang.String connect$default(java.lang.String, int, boolean, int, Object);
  public static final int norm1(org.example.kt.Point);
  public static final int pause-omuZujw(int);
  public static final java.lang.String describe(org.example.kt.Event);
  public static final int twice(int, kotlin.jvm.functions.Function1<...>);
  public static final int twiceInline(int, kotlin.jvm.functions.Function1<...>);
  public static final int callers(int);
  private static final int callers$lambda$0(int, int);
}
```

| In Kotlin | In the class file | Cost |
|:------------------------|:-------------------------------------------------|:-------------------------------|
| `String` parameter | A call of `Intrinsics.checkNotNullParameter()` at the start of public functions | One test |
| `String?` | The same type; the compiler did the checks | None |
| Default arguments | A second method, `connect$default`, with a bit mask of the missing arguments | A few tests |
| Property `x` | A private field, `getX()`, `setX()` for `var` | None after inlining |
| Extension function | A static method with the object as first argument | None |
| `data class` | `equals`, `hashCode`, `toString`, `copy`, `componentN` | Size: 6 methods or more |
| `value class` | The value itself; a hash in the name of the functions | None, an object if the type is generic |
| `object` | A class with a static field `INSTANCE` | One object |
| `companion object` | A second class, `Radio$Companion`; `const` is a constant of the outer class | One object, one call |
| `sealed` and `when` | `instanceof` tests; an exception if a new case appears later | Linear in the cases |
| Lambda | An object `Function1`, as in Java | One object if it captures |
| Lambda to an `inline` function | No object: the code is copied in the caller | Size |
| `by lazy` | A field `Lazy`, with a lock by default | One object, one lock |

: Constructions of Kotlin and their translation {#tbl-kotlin-constructs}

Three of them deserve attention.

**The null check is at the border.** Inside Kotlin the compiler proves that a `String` is not null. A Java caller proves nothing, so the
compiler adds a test at the start of each public function. It fails early, with a useful message, rather than later at some other place:

```
Parameter specified as non-null is null:
        method org.example.kt.InteropKt.nameLength, parameter name
```

After R8 the test remains, but the exception has no message. The service of permissions removes the tests completely with `-Xno-param-assertions`: it is only called by code that is
compiled with it.

**An inline function removes the object.** `callers()` calls the same function twice with the same lambda. The first call creates a `Function1`
with `invokedynamic` and calls `twice()`. The second leaves two additions in the caller. That is why
`filter`, `map`, `forEach`, `use`, and `synchronized` of the standard library are inline: they cost what a loop costs, plus the list that they create.

**A function type works on objects.** `(Int) -> Int` is `Function1<Integer, Integer>`: when the call is not inlined, the argument and the result are
[boxed]{.idx key="Kotlin!boxing"}. Java has a special interface for this case, `IntUnaryOperator`, and
Kotlin can use it, or declare a `fun interface`. [The measurements](#sec-kotlin-measures) show the difference.

## Coroutines {#sec-kotlin-coroutines}

The main thread of an application must never wait ([chapter 4](#ch-apps)). With callbacks, a sequence of three slow operations becomes three nested functions, and
the errors must be passed by hand. A [coroutine]{.idx} is a function that can stop at some points and leave the thread to others, then continue later. The
code reads like a sequence, and no thread waits.

### Suspend is a state machine {#sec-kotlin-suspend}

The language provides very little: the word [`suspend`]{.idx key="Kotlin!suspend"} and an interface, `Continuation`, with one method, `resumeWith(result)`. The rest is in libraries. `Suspend.kt` uses
only the standard library, to show what happens:

```{.kotlin include="04e-kotlin/src/org/example/kt/Suspend.kt" snippet="suspend"}
```

The compiler adds a parameter to the function, a `Continuation`, and changes its result to `Object`: the function returns either its result, or a special value,
`COROUTINE_SUSPENDED`, that means "I am not finished, you will be called back". The body becomes a `switch` on a state (we removed the names of the packages and added comments):

```console
$ ./show.sh SuspendKt measure
  public static final Object measure(Handler, String, Function1, Continuation);
        63: getfield      #88      // Field SuspendKt$measure$1.label:I
        66: tableswitch   { // 0 to 2
                       0: 92
                       1: 152
                       2: 248
                 default: 291
            }
...
       136: iconst_1
       137: putfield      #88      // Field SuspendKt$measure$1.label:I
       140: invokestatic  #131     // Method pauseFor:(Handler;J;Continuation;)Object;
       143: dup
       144: aload         6        // COROUTINE_SUSPENDED
       146: if_acmpne     186
       149: aload         6
       151: areturn                // leave the thread
       152: aload         5        // state 1: we come back here
```

![The states of the function `measure()`](figures/ch04e-states.pdf){#fig-kotlin-states width=100%}

The class `SuspendKt$measure$1` keeps the state: the field `label`, and `L$0`, `L$1`, `L$2` for the variables that must survive. A suspended coroutine is therefore an
object of a few dozen bytes on the heap, not a stack of a thread. This is also why `suspend` spreads: only a function with a continuation can call one that needs it.

### The dispatcher decides on the thread {#sec-kotlin-dispatchers}

Nothing above says *where* the function continues. This is the role of the [dispatcher]{.idx key="Kotlin!dispatcher"}, an element of the context that wraps each continuation. Ours posts a
message to a `Handler`:

```{.kotlin include="04e-kotlin/src/org/example/kt/Suspend.kt" snippet="dispatcher"}
```

Two coroutines started in the same thread alternate, and none of them blocks it:

```console
[looper] A starts
[looper] B starts
[looper] A continues
[looper] B continues
[looper] A ends: 1
[looper] B ends: 1
```

```{.seq caption="Two suspended functions in the thread of one Looper" #fig-kotlin-seq}
participants: Caller, Dispatcher, Looper thread, measure() A, measure() B
Caller -> Dispatcher: start A, start B
Dispatcher -> Looper thread: post(A), post(B)
Looper thread -> measure() A: resumeWith(), label 0
measure() A --> Looper thread: SUSPENDED, timer of 50 ms
Looper thread -> measure() B: resumeWith(), label 0
measure() B --> Looper thread: SUSPENDED, timer of 50 ms
Looper thread: free for input and drawing
Looper thread -> Dispatcher: timer of A: resumeWith()
Dispatcher -> Looper thread: post(A)
Looper thread -> measure() A: resumeWith(), label 1
```

The library [`kotlinx.coroutines`]{.idx} does the same with more care:

| Dispatcher | Threads | For |
|:----------------------|:--------------------------------------------------|:----------------------------------|
| `Dispatchers.Main` | The main looper, with an asynchronous `Handler` | User interface |
| `Dispatchers.Default` | A pool, one thread for each core, at least two | Computation |
| `Dispatchers.IO` | The same pool, with up to 64 threads or the number of cores | Calls that block: files, Binder |
| `asCoroutineDispatcher()` | Your `Executor` or `Handler` | Existing code of the platform |

: The usual dispatchers {#tbl-kotlin-dispatchers}

### Structured concurrency {#sec-kotlin-structured}

A thread that was started and forgotten is a leak. The library does not let you start a coroutine from nowhere: it always
belongs to a scope, and [three rules]{.idx key="Kotlin!structured concurrency"} follow [@kt-coroutines]. A parent ends after its children.
The cancellation of a parent cancels its children. The failure of a child cancels its siblings and goes up to the caller.

![The failure of one child, step by step](figures/ch04e-scope.pdf){#fig-kotlin-scope width=52%}

```{.kotlin include="04e-kotlin/src/org/example/kt/Structured.kt" snippet="scope"}
```

```console
slow: cancelled, resources closed
caller: no such sensor
```

[Cancellation]{.idx key="Kotlin!cancellation"} is cooperative. It is an exception, `CancellationException`, thrown at the next suspension point. Two mistakes follow. A loop that computes without any
suspension point cannot be cancelled; it must call `ensureActive()`. A `catch (e: Exception)` around a suspend function swallows the cancellation; it must throw it again:

```{.kotlin include="04e-kotlin/src/org/example/kt/Structured.kt" snippet="cancel"}
```

The other mistake is to believe that a blocking call becomes harmless inside a coroutine. `Thread.sleep()`, a read, or a Binder call blocks the thread under it. Move it with
`withContext(Dispatchers.IO)`.

In an application, the scope comes from the object that owns the work: `lifecycleScope` of an activity, `viewModelScope` of a view model. In SystemUI, scopes are injected and
live as long as the process.

A [Flow]{.idx key="Kotlin!Flow"} is the plural of a suspend function: a sequence of values that arrive with time. It is *cold*: the code runs for each
collector, when it collects, and `emit()` waits until the collector is ready, which regulates the producer without a queue.

```{.kotlin include="04e-kotlin/src/org/example/kt/Structured.kt" snippet="flow"}
```

### Comparison with the other tools {#sec-kotlin-async}

| Tool | A waiting task costs | Cancellation | Errors | Use it for |
|:---------------|:-----------------|:---------------------------|:----------------|:----------------------|
| `Thread` | A stack, a kernel task | `interrupt()` | End the process | A loop that lives long |
| `Handler`, `Looper` | A message | `removeCallbacks()` | End the process | Order in one thread; `system_server` |
| `Executor` | A thread of the pool | `Future.cancel()` | In the `Future` | Java code, computation |
| RxJava | A few objects | `dispose()` | A callback | Existing code |
| Coroutine | A few objects | By the scope | Exceptions, to the parent | Sequences, user interface |
| `WorkManager` | A row in a database | By its identifier | Retry policy | Work that survives the process |

: Tools for asynchronous work {#tbl-kotlin-async}

An exception that nobody catches ends the whole process, whatever the thread: `RuntimeInit` installs a handler, `KillApplicationHandler`, for all of them. Only `WorkManager` survives the death of the process, because it is built on jobs ([chapter 35](#ch-power)). On our device, 2,000 coroutines that wait 200 ms end after about
240 ms, and 2,000 threads after 320 to 600 ms depending on the load of the machine. Two thousand threads are possible; the difference is mostly in memory and in the scheduler.

::: note
Java has its own answer, the [virtual threads]{.idx}: threads managed by the runtime, that block without holding a kernel thread. Android 17 has their classes: `Thread.ofVirtual()`
exists. The implementation in ART depends on the flag `com.android.art.flags.virtual_thread_impl_v1`, which is disabled in the build of our device, and starting one there
ends with a `NullPointerException` in `Thread.start()`. Test before you rely on them.
:::

## With Java, Binder, and JNI {#sec-kotlin-interop}

Calling Java from Kotlin needs nothing. In the other direction, a library that is written in Kotlin for Java programs needs a few annotations [@kt-interop]:

```{.kotlin include="04e-kotlin/src/org/example/kt/Interop.kt" snippet="interop"}
```

| Subject | Problem | Solution |
|:-------------------|:-------------------------------------------------|:-------------------------------------|
| Default arguments | Java sees only the full method | `@JvmOverloads` generates the overloads |
| Companion | Java must write `Client.Companion.remote()` | `@JvmStatic`, `@JvmField`, `const` |
| Checked exceptions | Kotlin has none: `javac` refuses the `catch` | `@Throws(IOException::class)` |
| Lambda | `(Int) -> Unit` is `Function1` and returns `Unit` | `fun interface` |
| Null from Java | The type is `String!`, a [platform type]{.idx key="Kotlin!platform type"}, not checked | `@Nullable`, `@NonNull` in Java |
| Names | Functions in a class `InteropKt` | `@file:JvmName("Interop")` |
| `suspend` | Java sees a `Continuation` | Offer a callback or a `Future` |

: Kotlin seen from Java {#tbl-kotlin-interop}

The platform types are the hole in the null safety. `InteropUse.maybe()` has no annotation, Kotlin accepts `.length` on its result, and the program throws a `NullPointerException`. This is why the methods
of the framework carry `@NonNull` and `@Nullable`.

**Binder.** The compiler `aidl` has four languages: `java`, `cpp`, `ndk`, and `rust`. There is no Kotlin among them, and none is needed: Kotlin uses the classes generated for Java. Three rules
apply. The methods of the stub run in the threads of Binder, not in your scope: start a coroutine there, or answer directly. A call to
another process blocks: use `Dispatchers.IO`. The parameters may be null whatever the interface says, unless the AIDL file is annotated ([chapter 25](#ch-aidl)). The usual bridge for a callback interface is `suspendCancellableCoroutine` for one answer and
`callbackFlow` for many.

**JNI.** `external fun` is the word `native` of Java, and the rules of the names are those of the class file. A function outside of a class, in `Native.kt`, is a static method of `NativeKt`: its C name
is `Java_org_example_NativeKt_top`. In an `object`, the method is an instance method and receives a `jobject`, unless it has `@JvmStatic`.

::: warning
The binary interface of a library is not its source interface. Adding a parameter with a default value to a public function does not break any source, but the old method disappears from the
class file and the programs already compiled fail with `NoSuchMethodError`. Adding a property to a `data class` changes its constructor and `copy()` in the same way [@kt-compat]. Add
overloads instead, and avoid data classes in a stable interface.
:::

## Compose, a compiler plugin {#sec-kotlin-compose}

[Jetpack Compose]{.idx} describes a screen with functions instead of objects and XML files ([chapter 4](#ch-apps)). A function with
`@Composable` describes a part of the screen from its arguments. When the data changes, Compose calls the function again: this is a *recomposition*. It
would be too slow without the plugin, which changes the code of each composable. We compiled this file with the plugin of Kotlin 2.5.0 and the runtime 1.13.1:

```kotlin
@Composable fun Label(text: String) { println(text) }

@Composable fun Counter(name: String) {
    var count by remember { mutableStateOf(0) }
    Label("$name: $count")
}
```

The result, shortened: from the second command we keep the calls made by `Label()`, without the addresses.

```console
$ javap -p CounterKt.class
  public static final void Label(java.lang.String, androidx.compose.runtime.Composer, int);
  public static final void Counter(java.lang.String, androidx.compose.runtime.Composer, int);
...
$ javap -p -c CounterKt.class | grep invoke
  Composer.startRestartGroup:(I)Landroidx/compose/runtime/Composer;
  Composer.changed:(Ljava/lang/Object;)Z
  Composer.shouldExecute:(ZI)Z
  java/io/PrintStream.println:(Ljava/lang/Object;)V
  Composer.skipToGroupEnd:()V
  Composer.endRestartGroup:()Landroidx/compose/runtime/ScopeUpdateScope;
  ScopeUpdateScope.updateScope:(Lkotlin/jvm/functions/Function2;)V
```

As with `suspend`, the compiler adds hidden parameters: a `Composer`, that remembers the previous call, and a bit mask about the arguments. The body is inside a test: if no argument `changed`, the
function skips its work. At the end it registers a lambda that calls it again. Reading `count` tells the composer which function depends on it, so that a change of `count` runs `Counter` again and not the whole screen.

Two consequences for the performance. The test compares the arguments, with `equals()` for the types that the compiler knows to be stable, and by identity for the others, such as a `List` [@kt-skipping]. A list that is built again at each call is
therefore always "changed", even with the same content. And an application in Compose brings its toolkit in its APK, where views are
already in the memory of the zygote: it depends on R8 and on a baseline profile for its first start ([chapter 27](#ch-art)). Compose for other systems is in
[the chapter on cross-device frameworks](#ch-cross-platform).

## Kotlin in the platform build {#sec-kotlin-soong}

Soong compiles the `.kt` files of any Java module: `java_library`, `android_app`, `android_library`. The compiler is a prebuilt in `external/kotlinc`. The code is in
`build/soong/java/kotlin.go`, and these properties exist in `base.go`:

| Property | Effect |
|:----------------------------|:----------------------------------------------------------------------|
| `srcs: ["src/**/*.kt"]` | Kotlin files next to the Java files |
| `kotlincflags` | Options of the compiler; `-no-jdk`, `-no-stdlib`, `-language-version` are refused |
| `kotlin_lang_version` | `1.9` or `2`; the default comes from the flag `RELEASE_KOTLIN_LANG_VERSION` |
| `kotlin_plugins` | Compiler plugins |
| `enable_ksp` | KSP instead of kapt for the plugins |
| `static_kotlin_stdlib` | `false` if somebody else provides the library; `true` by default |
| `kotlin_incremental` | Compile only what changed |
| `common_srcs` | Common sources of a multiplatform library |

: Kotlin in `Android.bp` {#tbl-kotlin-soong}

The Compose plugin needs no property: Soong adds it when `static_libs` contains `androidx.compose.runtime_runtime`. The
[incremental compilation]{.idx key="Kotlin!incremental compilation"} is off by default and comes with `SOONG_PARTIAL_COMPILE=true`; it does not exist for multiplatform modules.
The modules that depend on a Kotlin library do not wait for its code. A plugin, `jvm-abi-gen`, produces a jar with the signatures only, and nothing above is compiled again if the signatures did not change. This is the
equivalent of what Turbine does for Java ([chapter 10](#ch-build)).

Rules for a product:

- In an application of the platform: use Kotlin freely, with `optimize` enabled.
- In a library of the boot class path or an SDK library: Java. If Kotlin is necessary, do as `services.permission`: a static library, jarjar, a shrinker.
- In a public interface: the [guidelines of the API]{.idx key="API!guidelines"} ask for `@JvmStatic` and `@JvmField` on companions, so that Java programs keep a normal interface [@kt-api].

## Java and Kotlin, measured {#sec-kotlin-measures}

### Compilation {#sec-kotlin-compile-time}

`compile-time.sh` generates 300 classes with the same content in each language: two fields, `equals()`, `hashCode()`, a loop, a call to the previous class.

| | Lines | Time | One line of code | Class files |
|:----------------------|---------:|------------:|--------------:|-------------:|
| `javac` 24 | 4,800 | 1.4 s | 0.46 s | 254 KB |
| `kotlinc` 2.5.0 | 2,100 | 14.5 s | 4.8 s | 818 KB |

: Compilation of 300 equivalent classes, best of 3 {#tbl-kotlin-compile}

The third column is the price of the start: `kotlinc` is a large program that begins cold in a virtual machine. Build systems keep it alive in a daemon and compile only what changed, so that the
difference in daily work is smaller than this one. The class files of Kotlin are three times larger because of the metadata and because a `data class` also has `copy()`, `toString()`, and `componentN()`, which our Java
classes do not have.

### Execution {#sec-kotlin-run-time}

`BenchJava.java` and `BenchKotlin.kt` do the same work, each written in the usual way of its language:

```{.kotlin include="04e-kotlin/src/org/example/kt/BenchKotlin.kt" snippet="kotlin"}
```

The Java half has a `record`, a stream with `mapToLong()`, and an `IntUnaryOperator` ([the example](#app-scripts) contains it). Each work handles 1,000 elements. `bench.sh`
runs each language in a new virtual machine, in three modes: compiled by `dex2oat` with the filter `speed`, with the JIT compiler after a warm-up, and interpreted. One pass
runs all the combinations, for the D8 file then for the R8 file, and we made 12 passes. [The table](#tbl-kotlin-run) gives the *smallest* time of the 12, and
the median number of bytes allocated, which hardly changes between the modes.

| Work, for 1,000 elements | Language | Compiled | JIT | Interpreted | Bytes |
|:---------------------------------|:---------|---------:|-------:|-----------:|--------:|
| Loop on an array | Java | 0.60 | 0.65 | 5.2 | 0 |
| | Kotlin | 0.79 | 0.58 | 5.4 | 0 |
| Keys of a `HashMap` | Java | 44 | 71 | 114 | 56,000 |
| | Kotlin | 43 | 36 | 124 | 56,000 |
| Filter, map, sum: stream | Java | 24 | 10 | 62 | 310 |
| ... lists | Kotlin | 25 | 16 | 65 | 16,600 |
| ... sequence | Kotlin | 16 | 11 | 204 | 7,800 |
| Function argument, D8 | Java | 0.60 | 0.63 | 35 | 0 |
| | Kotlin | **13** | **13** | 70 | **27,900** |
| Function argument, R8 | Java | 0.62 | 0.80 | 8.2 | 0 |
| | Kotlin | 0.55 | 0.63 | 21 | 0 |
| ... `inline`, D8 | Kotlin | 0.55 | 0.52 | 11 | 0 |

: Time in microseconds and allocation; D8 file except where noted {#tbl-kotlin-run}

First, what these times can prove. The device is virtual, and the machine under it was busy (a load of 20 to 41 during the run): the medians are about twice the minima. The loop on an array
gives the same DEX instructions in both languages, after one null check in Kotlin, and its times go from 0.54 to 0.79 microseconds. A difference smaller than a factor of two in this table is therefore noise, and nobody should conclude from it that a language is
faster. The allocations do not have this problem: they are the same at each pass.

What remains:

- **The language does not matter for ordinary code.** Loops, `record` against `data class`, keys of a map: the same work, the same bytes.
- **A function type that is not inlined costs a factor of twenty.** `(Int) -> Int` boxes the argument and the result. `Integer.valueOf()` keeps the values up to 127 ready, so 872 of our 1,000 values need
  an object of 16 bytes, twice: 27,904 bytes, and we measure about 27,930. Java avoids it with `IntUnaryOperator`. In Kotlin, `inline` avoids it.
- **R8 removes this difference** in compiled code: it copied the function into its caller. Only the interpreter still boxes the result once (13,960 bytes). The compiler of ART removes that last object. Measure the build that you
  deliver, never the debug build.
- **Chains on lists allocate a list at each step**: 16 KB here, 50 times more than the stream. A sequence halves it, because the values are still boxed. In a function that runs for each frame, write the loop.
- **In the interpreter, small objects are expensive**: the sequence takes three times longer than the lists. This is the state of an application at its first start without a profile.

To repeat it, run `bench.sh 12 kt-d8` and `bench.sh 12 kt-r8` on the device. Compare lines of one run only: shorter runs that we made before, at other loads, gave the same allocations and times that differ by up to a factor of two.

### What to compare {#sec-kotlin-java}

| | Java | Kotlin |
|:------------------------|:--------------------------------------|:------------------------------------------|
| Null | At run time; annotations and tools | In the type, except at the border |
| Values | `record`: final fields | `data class`: `copy()`, mutable or not |
| Closed hierarchies | `sealed`, `switch` on types | `sealed`, `when` |
| Functions | In classes; lambdas | Anywhere; inline, extensions, defaults |
| Asynchronous code | `Executor`, `CompletableFuture` | Coroutines, checked by the compiler |
| Checked exceptions | Yes | No |
| Language level | Limited by desugaring and `min_sdk_version` | The library is in the APK: the same everywhere |
| Time of compilation | Short | Longer; needs a daemon |
| Size | None added | A library, to shrink with R8 |
| Binary interface | Easy to predict | Traps: defaults, data classes |
| Generated code | Close to the source | Must be learned: this chapter |
| Compose | Not possible | Yes |
| In AOSP | Framework, services, core libraries | SystemUI, Launcher, Settings, modules |

: Java and Kotlin {#tbl-kotlin-java}

Google reports that the rewriting in Kotlin of one of its applications, Home, reduced the code by 33 % and the crashes caused by a null pointer by 30 % [@kt-first]. These are the figures of one
team about one program, by a company that promotes the language. The first one is easy to believe: our 300 classes have 2,100 lines instead of 4,800.

A Java team learns to read Kotlin in days. What takes longer is what this chapter describes: the scopes and the cancellation, the hidden allocations, and the binary interface. The features themselves are not unique:

| | Kotlin | Swift | Dart | C# | Rust |
|:-----------------|:---------------|:----------------|:---------------|:---------------|:-----------------|
| Null in the type | Yes | Yes | Yes | Warnings | Yes (`Option`) |
| Asynchronous | `suspend` | `async` | `async` | `async` | `async` |
| Memory | Collector | Reference counts | Collector | Collector | Ownership |
| On Android runs as | DEX in ART | Native code | Native code | .NET runtime or native | Native code |

: Kotlin and its neighbors {#tbl-kotlin-neighbors}

Only Kotlin and Java run inside ART and call the framework directly. The others pass by JNI or by a channel of messages, which [the chapter on languages](#ch-languages) measures.

::: exercises
1. Run `./show.sh ConstructsKt connect` in `examples/04e-kotlin`. Which value of the mask does a caller pass for `connect("h", retry = false)`?
2. Add a function `fun f(t: Millis?): Int` to `Constructs.kt` and look at its signature. Why is it no longer an `int`?
3. In `Structured.kt`, replace `awaitCancellation()` by `Thread.sleep(3000)`. When does the caller receive the exception, and why?
4. In `withLoop()`, put `delay(10)` in a `try` that catches `CancellationException` and ignores it. What happens after the timeout of 100 ms?
5. Count the classes of Compose in `Settings.apk` of the device with `dexdump`, and compare with SystemUI.
6. Write the dispatcher of `Suspend.kt` for an `Executor` instead of a `Handler`. What must be true of the executor for the order of the messages to be kept?
7. A vendor wants to write a library of the boot class path in Kotlin. List what can go wrong, and what `services.permission` does about each point.
:::

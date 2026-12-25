# Java and Kotlin for C Programmers {#app-java}

Much of the platform described in this book is written in Java, and a part of it in Kotlin. You do not need to be able to
design a program in these languages to follow a call through `system_server`, but you must read them without mistakes.
This appendix gives what is needed, by comparison with C. All the code is in `examples/91-java`; it runs on the
device without an application, with [`app_process`]{.idx}, the program that also runs the zygote:

```console
$ adb push bin/primer.apk /data/local/tmp/
$ adb shell CLASSPATH=/data/local/tmp/primer.apk \
      app_process /system/bin org.example.primer.Primer
```

`javac` compiles a source to class files, one for each class; D8 translates them to DEX; the runtime finds the class `org.example.primer.Primer` by its name in the files of
the [class path]{.idx} and calls its method `main()`. There is no link step: names are resolved when the class is first used. Soong compiles the platform code
for Java 21 by default, and D8 rewrites what an older device does not have.

## What replaces what {#sec-java-table}

| In C | In Java | In Kotlin |
|:------------------------------|:-----------------------------------|:----------------------------|
| `struct` | `class`, or `record` for plain values | `class`, `data class` |
| Table of function pointers | `interface` | `interface` |
| Function | `static` method of a class | `fun`, in a class or not |
| `const int N = 3;` | `static final int N = 3;` | `const val N = 3` |
| `#define`, `#ifdef` | None: a constant tested by `if` | None |
| `#include` | `import`: only shortens names | `import` |
| `typedef` | None | `typealias` |
| `malloc()`, `free()` | `new`, and the collector | A call of the constructor |
| `int *p`, `p + 1` | A reference; no arithmetic | A reference |
| `NULL` | `null` | `null`, only in a type `T?` |
| `-errno` | An exception | An exception |
| `goto out;` to clean up | `finally`, try-with-resources | `use { }` |
| `pthread_mutex_lock()` | `synchronized (object) { }` | `synchronized(object) { }` |
| `dlsym()` | Reflection | Reflection |
| `extern` in a library | `native` method, JNI | `external fun` |
| `static` function in a file | `private`, or nothing: the package | `private`, `internal` |

: From C to Java and Kotlin {#tbl-java-c}

::: {.history title="From the 2014 course"}
The course listed what Java does not have: enumerations, among others. Java has `enum` since its version 5 (2004), and each value is an object with methods. Lambdas, records, `switch` on types,
and `var` for local variables came to Android after the course.
:::

## Values and references {#sec-java-values}

A variable of a primitive type (`boolean`, `byte`, `char`, `short`, `int`, `long`, `float`, `double`) contains its value. Any other variable contains a reference to an object of the heap. Assignment and arguments copy
the value, or the reference, never the object.

```{.java include="91-java/src/org/example/primer/Primer.java" snippet="values"}
```

```console
byte -16, as unsigned 240, b >> 4 = -1, b >>> 28 = 15
a[0] = 42, length 3
s == t: false, s.equals(t): true
```

Three traps for a C programmer are in these lines:

- **Integers are signed.** `& 0xff` appears wherever Java reads a protocol. The sizes are the same on every processor, and overflow is defined: it wraps.
- **`==` compares references** for objects. Two strings with the same letters are equal with `equals()`, not always with `==`.
- **A `String` is immutable.** `s + t` creates a new one. In a loop, use a `StringBuilder`.

## Classes and interfaces {#sec-java-classes}

An [interface]{.idx key="Java!interface"} is what the kernel does with `struct file_operations`: a table of functions, that several implementations fill. The compiler builds the table and passes `this`.

```{.java include="91-java/src/org/example/primer/Primer.java" snippet="interface"}
```

![The objects of the example: a reference, an object, its class](figures/ch91-object.pdf){#fig-java-object width=88%}

A method call goes through the class of the object, not through the type of the variable: all methods are virtual, except `private`, `static`, and `final` ones. A class has one parent (`extends`) and any
number of interfaces (`implements`). `super.method()` calls the version of the parent, which the callbacks of the framework often require.

| Word | Meaning |
|:----------------------|:------------------------------------------------------------------------|
| `public` | Visible from everywhere, *if* the class path contains the class |
| `protected` | From the package and the subclasses |
| nothing | From the package: the usual visibility inside `system_server` |
| `private` | From the class |
| `static` | Belongs to the class, not to an object |
| `final` | Variable assigned once; method not replaced; class not extended |
| `abstract` | Without a body: a subclass must give it |
| `volatile` | Each read sees the last write of another thread; not a lock |
| `transient` | Not saved by the serialization of Java |
| `@Override` and others | [Annotations]{.idx key="Java!annotation"}: data about the code, for the compiler, the tools, or the runtime |

: The words before a declaration {#tbl-java-modifiers}

A class can contain others. A `static` nested class is only a matter of names. A nested class without `static` keeps a hidden reference to the object that created it, `Outer.this`; that is how an old
`Handler` keeps an activity in memory. The class file is called `Outer$Inner`, a form that you will see in all the traces.

## Functions as values {#sec-java-lambda}

```{.java include="91-java/src/org/example/primer/Primer.java" snippet="lambda"}
```

A [lambda]{.idx key="Java!lambda"} is an object that implements an interface with one abstract method. In C, the same need gives a function pointer and a `void *cookie`: here the captured variables are the cookie. The framework uses this form
everywhere: `mHandler.post(() -> updateState())` puts an object in the queue of another thread. `this::update` is a short form for `() -> update()`.

## Errors and resources {#sec-java-exceptions}

```{.java include="91-java/src/org/example/primer/Primer.java" snippet="exceptions"}
```

```console
closed
caught: length=4; index=4
finally
```

An exception leaves the blocks and the functions one after the other until a `catch` that accepts its class. Every array access and every reference is checked, so the errors of C that corrupt the memory become
`ArrayIndexOutOfBoundsException` and `NullPointerException`, with the line where they happened.

There are two families. The *checked* exceptions, such as `IOException` and `RemoteException`, must be caught or declared (`throws`), or the compiler refuses the program. The others derive from
`RuntimeException` or `Error`. One that nobody catches ends the thread, and in an application or in `system_server` the whole process ([chapter 30](#ch-system-server)).

Read a trace from the top: the first line is the class and the message, the second is where it was thrown. Then look for the last `Caused by:`, which is the origin.

## Containers and types {#sec-java-collections}

```{.java include="91-java/src/org/example/primer/Primer.java" snippet="collections"}
```

```console
{Point[x=1, y=2]=2}, equal: true
```

`List<Point>` is a [generic type]{.idx key="Java!generics"}: the compiler checks the element type, then forgets it. In the DEX file there is only `List`, and the casts that the compiler added. A container holds references, so `int` becomes an
`Integer` object: this *boxing* is silent and costs an allocation for most values. That is why Android has its own containers, `SparseArray`, `IntArray`, `LongSparseArray`, with primitive keys, and `ArrayMap`, smaller than `HashMap` for a few entries. You
will find them in all the services.

## Threads and locks {#sec-java-threads}

```{.java include="91-java/src/org/example/primer/Primer.java" snippet="threads"}
```

`counter = 40000`, always; without `synchronized`, less. Any object can be a lock, with `synchronized`, and a condition, with `wait()` and `notifyAll()`. The lock is recursive and is released when the block is left, by an exception too. Each thread of
Java is a thread of the kernel, visible in `ps -T`. In the framework, `synchronized (mLock)` is the first thing to look for in a method, and the field `mLock` tells what is protected.

## Memory {#sec-java-memory}

There is no `free()`. The [garbage collector]{.idx} finds the objects that no reference can reach any more and takes their memory back, without a promise on the time ([chapter 27](#ch-art)). Two consequences:

- A *leak* in Java is a reference that somebody forgot: a listener that was not unregistered, a static list, a nested class.
- The collector knows nothing about file descriptors or native memory. Close them: `close()`, `recycle()`, `release()`, or try-with-resources. `finalize()` is not a destructor and is not guaranteed to run.

A reference can be weak (`WeakReference`): the collector may take the object, and `get()` then returns `null`.

## Reflection and JNI {#sec-java-reflection}

```{.java include="91-java/src/org/example/primer/Primer.java" snippet="reflection"}
```

[Reflection]{.idx key="Java!reflection"} finds a class and a method by name at run time. Here it calls a class that the SDK does not show. Our program may do it because it runs from the shell; for a normal application, ART refuses the interfaces of the framework that are not
public ([chapter 27](#ch-art)). Tools that shrink the code do not see the names in strings: this is the usual reason for a crash that exists only in the release build.

A method declared `native` has its body in C or C++. The runtime looks for `Java_org_example_Class_method`, or the library registers a table at its load with `RegisterNatives()`, as the framework does.

## Reading the framework {#sec-java-aosp}

A real class, almost complete, from `frameworks/base/core/java/com/android/server/LocalServices.java`:

```java
public final class LocalServices {
    private LocalServices() {}

    private static final ArrayMap<Class<?>, Object> sLocalServiceObjects =
            new ArrayMap<Class<?>, Object>();

    public static <T> T getService(Class<T> type) {
        synchronized (sLocalServiceObjects) {
            return (T) sLocalServiceObjects.get(type);
        }
    }

    public static <T> void addService(Class<T> type, T service) {
        synchronized (sLocalServiceObjects) {
            if (sLocalServiceObjects.containsKey(type)) {
                throw new IllegalStateException("Overriding service registration");
            }
            sLocalServiceObjects.put(type, service);
        }
    }
```

A private constructor: nobody creates this object, the class is only a place for functions. A static map, protected by itself. `<T> T getService(Class<T> type)`: the argument is a class, and the result has this type, so that the caller needs no cast. This
is the registry that lets the services of `system_server` call each other without Binder ([chapter 30](#ch-system-server)).

| You see | It means |
|:-------------------------------|:--------------------------------------------------------------------|
| `mName`, `sName`, `NAME` | Field of an object, static field, constant |
| `fooLocked()`, `fooLPr()` | The caller must already hold the lock |
| `@GuardedBy("mLock")` | This field is read and written under this lock |
| `@NonNull`, `@Nullable` | What may be null; checked by tools, not by the runtime |
| `@hide` in a comment | Public in Java, but not in the SDK |
| `@SystemApi`, `@TestApi` | In the SDK of the system, or of the tests |
| `IFoo`, `IFoo.Stub`, `FooManager` | AIDL interface, its server side, the class for the applications |
| `Slog.w(TAG, ...)` | The log of the system (`logcat -b system`) |
| `Binder.clearCallingIdentity()` | From here, act as the system and not as the caller |
| `oneway` | The Binder call does not wait |

: Conventions of the framework {#tbl-java-conventions}

## Kotlin in one page {#sec-java-kotlin}

```{.kotlin include="91-java/src/org/example/primer/KotlinPrimer.kt" snippet="kotlin"}
```

```console
Reading(name=constant, value=7), 0xff, equal: false
one digit, 3, -1
2, 3
```

| Kotlin | Meaning |
|:----------------------------|:-------------------------------------------------------------------|
| `val`, `var` | Variable assigned once, variable |
| `name: Type` | The type comes after; often left out |
| `Type?`, `?.`, `?:`, `!!` | May be null; call if not null; value if null; throw if null |
| `x.name = 3` | Calls the setter `setName(3)` |
| `if`, `when`, `try` | Are expressions, with a value |
| `{ x -> x + 1 }`, `it` | Lambda; the name of a single parameter |
| `f(1) { ... }` | A lambda in last position, written after the parentheses |
| `==`, `===` | `equals()`, same reference |
| `x.let { }`, `apply { }`, `use { }` | Call the block with `x`; in `x`; then close `x` |
| `object`, `companion object` | One instance; the static part of a class |
| `is`, `as`, `as?` | Test of type, cast, cast or null |
| `suspend` | May stop and continue later |

: To read Kotlin {#tbl-java-kotlin}

`fun` may stand outside of a class, and nothing ends with a semicolon. `sensor.read()` in the example is a Java method: the two languages share the same objects. What the
compiler generates for each of these forms, and what it costs, is the subject of [the chapter on Kotlin](#ch-kotlin).

::: exercises
1. In `Primer.java`, remove `synchronized` and run the program five times. What does `counter` contain, and why is it never more than 40,000?
2. Predict the output of `System.out.println((byte) 200 + " " + ((byte) 200 & 0xff));`, then verify it.
3. `Integer a = 127, b = 127;` then `Integer a = 128, b = 128;`: what does `a == b` give, on a JVM and on the device? Repeat with values that come from `Integer.parseInt(args[0])`. Look at `Integer.valueOf()` in `libcore`, and at the DEX code.
4. Make `Constant` a nested class without `static`. Which error does the compiler give in `functions()`, and what is missing?
5. Find in `frameworks/base/services` a method whose name ends in `Locked`, and list its callers that hold the lock.
6. Write `length()` of `KotlinPrimer.kt` in Java. How many lines, and what happens if you forget the test?
:::

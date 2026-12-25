/*
 * Primer.java - the parts of Java that surprise a C programmer, one method for each.
 *
 * It runs without an application: app_process, the program of Zygote, starts a runtime and calls
 * main(). The commands am, pm and content of the shell work in the same way.
 */
package org.example.primer;

import java.io.Closeable;
import java.lang.reflect.Method;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.concurrent.CountDownLatch;

public class Primer {
    /* [snippet:values] */
    /** Primitive types are values; everything else is a reference to an object of the heap. */
    static void values() {
        byte b = (byte) 0xf0;                   // every integer type is signed, except char
        int unsigned = b & 0xff;                // the usual idiom to read a byte of a protocol
        System.out.println("byte " + b + ", as unsigned " + unsigned + ", b >> 4 = " + (b >> 4)
                + ", b >>> 28 = " + (b >>> 28)); // >>> shifts zeros in, >> copies the sign

        int[] a = {1, 2, 3};
        int[] same = a;                         // copies the reference, not the array
        same[0] = 42;
        System.out.println("a[0] = " + a[0] + ", length " + a.length);

        String s = "abc", t = new String("abc");
        System.out.println("s == t: " + (s == t) + ", s.equals(t): " + s.equals(t));
    }
    /* [/snippet] */

    /* [snippet:interface] */
    /** An interface: a table of functions, like the structures of function pointers of the kernel. */
    public interface Sensor {
        int read();                             // abstract: no body, public

        default String describe() {             // with a body, that a class may replace
            return getClass().getSimpleName() + " = " + read();
        }
    }

    /** A class extends one class and implements any number of interfaces. */
    static class Constant implements Sensor {
        private final int value;                // assigned once, in the constructor

        /** The constructor: the name of the class, no return type. */
        Constant(int value) {
            this.value = value;
        }

        @Override                               // the compiler checks that such a method exists
        public int read() {
            return value;
        }
    }
    /* [/snippet] */

    /* [snippet:lambda] */
    /** Three ways to give a function to another one. */
    static void functions() {
        Sensor object = new Constant(1);
        Sensor anonymous = new Sensor() {       // a class without a name, declared where it is used
            @Override
            public int read() {
                return 2;
            }
        };
        int captured = 3;                       // copied into the lambda, so it must not change
        Sensor lambda = () -> captured;         // allowed: the interface has one abstract method
        System.out.println(object.read() + " " + anonymous.read() + " " + lambda.read()
                + ", " + object.describe());
    }
    /* [/snippet] */

    /* [snippet:exceptions] */
    /** A resource that must be closed, such as a file or a Cursor. */
    static class Resource implements Closeable {
        /** Runs at the end of the try block, whatever happens. */
        @Override
        public void close() {
            System.out.println("closed");
        }
    }

    /** Errors are objects that unwind the stack, instead of return codes. */
    static void exceptions() {
        try (Resource r = new Resource()) {     // close() is called on every path
            int[] a = new int[4];               // filled with zeros
            a[4] = 1;                           // checked: no silent memory corruption
        } catch (ArrayIndexOutOfBoundsException e) {
            System.out.println("caught: " + e.getMessage());
        } finally {
            System.out.println("finally");
        }
    }
    /* [/snippet] */

    /* [snippet:collections] */
    /** A record: a class that only carries values; equals(), hashCode() and toString() are given. */
    record Point(int x, int y) { }

    /** Containers with a type parameter, checked by the compiler and erased in the DEX file. */
    static void collections() {
        List<Point> list = new ArrayList<>();
        list.add(new Point(1, 2));
        list.add(new Point(1, 2));
        Map<String, Integer> count = new HashMap<>();   // Integer, not int: only references
        for (Point p : list) {
            count.merge(p.toString(), 1, Integer::sum);
        }
        System.out.println(count + ", equal: " + list.get(0).equals(list.get(1)));
    }
    /* [/snippet] */

    /* [snippet:threads] */
    private static int counter;

    /** Any object is also a lock. Every thread is a thread of the kernel. */
    static void threads() throws InterruptedException {
        Object lock = new Object();
        CountDownLatch done = new CountDownLatch(4);
        for (int i = 0; i < 4; i++) {
            new Thread(() -> {
                for (int n = 0; n < 10_000; n++) {
                    synchronized (lock) {       // unlocked at the end of the block, even on an error
                        counter++;
                    }
                }
                done.countDown();
            }, "worker-" + i).start();
        }
        done.await();
        System.out.println("counter = " + counter);
    }
    /* [/snippet] */

    /* [snippet:reflection] */
    /** Reflection: find a method by its name at run time, as dlsym() does, but with types. */
    static void reflection() throws Exception {
        Class<?> c = Class.forName("android.os.SystemProperties");      // hidden from the SDK
        Method get = c.getMethod("get", String.class);
        System.out.println("release " + get.invoke(null, "ro.build.version.release"));
    }
    /* [/snippet] */

    /** The entry point, as in any Java program. */
    public static void main(String[] args) throws Exception {
        values();
        functions();
        exceptions();
        collections();
        threads();
        reflection();
        KotlinPrimerKt.kotlin(new Constant(7));
    }
}

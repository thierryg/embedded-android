// Main.java - five small loops, each with one kind of work. cbench.cpp has the same ones in C++.
//
//   main(ROUNDS)   prints for each loop: name, first round, median of the rounds (us), result
//
// The first round of a loop runs before the JIT compiler had time to work: compare it with the
// median. The result is printed so that the compiler cannot remove the loop, and so that the
// test can check that Java and C++ do the same work.
package org.example.bench;

import java.util.Arrays;
import java.util.function.LongSupplier;

public class Main {
    /** Arithmetic on registers: a linear congruential generator. */
    static long arith() {
        int x = 1;
        long sum = 0;
        for (int i = 0; i < 1_000_000; i++) {
            x = x * 1103515245 + 12345;
            sum += (x >>> 16) & 0x7fff;
        }
        return sum;
    }

    /** Array accesses with their bounds checks: the sieve of Eratosthenes. */
    static long sieve() {
        byte[] composite = new byte[500_000];
        long primes = 0;
        for (int i = 2; i < composite.length; i++) {
            if (composite[i] != 0) continue;
            primes++;
            for (int j = i * 2; j < composite.length; j += i) composite[j] = 1;
        }
        return primes;
    }

    /** Floating point: the product of two matrices of 96 x 96. */
    static long matrix() {
        final int n = 96;
        double[] a = new double[n * n], b = new double[n * n], c = new double[n * n];
        for (int i = 0; i < n * n; i++) {
            a[i] = i % 7;
            b[i] = i % 11;
        }
        for (int i = 0; i < n; i++)
            for (int k = 0; k < n; k++) {
                double v = a[i * n + k];
                for (int j = 0; j < n; j++) c[i * n + j] += v * b[k * n + j];
            }
        double sum = 0;
        for (double v : c) sum += v;
        return (long) sum;
    }

    /** What the loop of calls() calls. */
    abstract static class Shape {
        abstract int area(int side);
    }

    static final class Square extends Shape {
        /** The first implementation. */
        @Override
        int area(int side) {
            return side * side;
        }
    }

    static final class Stripe extends Shape {
        /** The second one. */
        @Override
        int area(int side) {
            return side * 3;
        }
    }

    static final class Triangle extends Shape {
        /** The third one: the call cannot be replaced by a single target. */
        @Override
        int area(int side) {
            return side * side / 2;
        }
    }

    /** Virtual calls with three possible targets. */
    static long calls() {
        Shape[] shapes = {new Square(), new Stripe(), new Triangle()};
        long sum = 0;
        for (int i = 0; i < 600_000; i++) sum += shapes[i % 3].area(i & 255);
        return sum;
    }

    /** One element of the list of objects(). */
    static final class Node {
        final int value;
        final Node next;

        /** Adds an element in front of a list. */
        Node(int value, Node next) {
            this.value = value;
            this.next = next;
        }
    }

    /** Allocation: lists of 1000 objects that become garbage. */
    static long objects() {
        long sum = 0;
        for (int list = 0; list < 200; list++) {
            Node head = null;
            for (int i = 0; i < 1000; i++) head = new Node(i + list, head);
            for (Node n = head; n != null; n = n.next) sum += n.value;
        }
        return sum;
    }

    /** Runs one loop several times and prints its line. */
    static void run(String name, int rounds, LongSupplier loop) {
        long[] us = new long[rounds];
        long result = 0;
        for (int i = 0; i < rounds; i++) {
            long start = System.nanoTime();
            result = loop.getAsLong();
            us[i] = (System.nanoTime() - start) / 1000;
        }
        long first = us[0];
        Arrays.sort(us);
        System.out.println(name + " " + first + " " + us[rounds / 2] + " " + result);
    }

    /** Entry point, called by dalvikvm. */
    public static void main(String[] args) {
        int rounds = args.length > 0 ? Integer.parseInt(args[0]) : 15;
        run("arith", rounds, Main::arith);
        run("sieve", rounds, Main::sieve);
        run("matrix", rounds, Main::matrix);
        run("calls", rounds, Main::calls);
        run("objects", rounds, Main::objects);
    }
}

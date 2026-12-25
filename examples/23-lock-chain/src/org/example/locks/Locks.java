// Locks.java - a chain of blocked threads, like those of a system_server that hangs, and a deadlock.
//
//   "slow"    holds the lock Packages and does a long input or output (here: it sleeps)
//   "binder"  holds the lock Activities and waits for Packages
//   "main"    waits for Activities: the user sees a frozen screen, and "main" is innocent
//   "left" and "right" wait for each other
package org.example.locks;

public class Locks {
    static class Packages {}

    static class Activities {}

    static class Left {}

    static class Right {}

    static final Object PACKAGES = new Packages(), ACTIVITIES = new Activities();
    static final Object LEFT = new Left(), RIGHT = new Right();

    /** Sleeps, without the exception. */
    static void pause(long ms) {
        try {
            Thread.sleep(ms);
        } catch (InterruptedException e) {
            throw new RuntimeException(e);
        }
    }

    /** Takes a lock, waits a little, then takes a second one. */
    static void takeBoth(Object first, Object second) {
        synchronized (first) {
            pause(300);
            synchronized (second) {
                pause(1);
            }
        }
    }

    /** Starts the four threads, then blocks the main one. */
    public static void main(String[] args) {
        new Thread(() -> {
            synchronized (PACKAGES) {
                pause(20_000);
            }
        }, "slow").start();
        pause(100);
        new Thread(() -> takeBoth(ACTIVITIES, PACKAGES), "binder").start();
        new Thread(() -> takeBoth(LEFT, RIGHT), "left").start();
        new Thread(() -> takeBoth(RIGHT, LEFT), "right").start();
        pause(100);
        System.out.println("ready");
        synchronized (ACTIVITIES) {
            System.out.println("not reached before the end of slow");
        }
        System.exit(0);
    }
}

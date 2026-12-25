// longest.go: Go, built with -buildmode=c-shared. The library contains the Go run time:
// scheduler, garbage collector, and one thread or more that it starts when it is loaded.
package main

import "C"
import "unsafe"

// [snippet:go]
// The comment "export" makes the function visible from C, thus from JNI.
// It returns start * 1000 + steps for the longest chain that starts below limit.
//
//export Java_org_example_polyglot_Natives_golang
func Java_org_example_polyglot_Natives_golang(env, class unsafe.Pointer, limit int32) int64 {
	var best, most int64
	for start := int64(1); start < int64(limit); start++ {
		n, steps := start, int64(0)
		for ; n != 1; steps++ {
			if n%2 == 0 {
				n /= 2
			} else {
				n = 3*n + 1
			}
		}
		if steps > most {
			best, most = start, steps
		}
	}
	return best*1000 + most
}

// [/snippet]

// main is required by the compiler and never called in a shared library.
func main() {}

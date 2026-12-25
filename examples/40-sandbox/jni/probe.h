// probe.h - interface of probe.cpp, shared by the native program and the JNI library.
#pragma once
#include <string>

// Return the report: one line per property or attempt, the name in the first 32 columns.
std::string probe(const std::string &directory);

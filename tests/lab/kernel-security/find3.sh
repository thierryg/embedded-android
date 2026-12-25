#!/bin/bash
# find3.sh - read how init and libprocessgroup create cgroups and set memory limits
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp
grep -nE "createProcessGroup|setProcessGroup|swappiness|memcg|soft_limit|limit_in_bytes|limit_percent|limit_property|task_profiles|SetTaskProfiles|cgroup" system/core/init/service.cpp system/core/init/service_utils.cpp system/core/init/service_parser.cpp | cut -c1-170
echo; sed -n 80,150p system/core/libprocessgroup/processgroup.cpp
grep -nE "^(int|bool|static|std::string|const char|void|ssize_t|uint64_t)[^;]*\(" system/core/libprocessgroup/processgroup.cpp system/core/libprocessgroup/cgroup_map.cpp system/core/libprocessgroup/task_profiles.cpp | cut -c1-190

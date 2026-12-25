"""schema2json.py - turn "name value" lines into a JSON object, for a genrule."""
import json
import sys

result = {}
for path in sys.argv[1:]:
    with open(path, encoding="utf-8") as f:
        for line in f:
            if line.strip() and not line.startswith("#"):
                name, value = line.split()
                result[name] = int(value)
json.dump(result, sys.stdout, indent=4, sort_keys=True)
print()

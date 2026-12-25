#!/usr/bin/env python3
"""report.py - decide whether a report of the CTS, or of another suite of Tradefed, is good.

Usage: report.py [-w WAIVERS] [-d DAY] [test_result.xml]

  -w WAIVERS  accepted failures, one per line: MODULE CLASS#TEST LAST_DAY REASON
  -d DAY      the day of the decision, YYYY-MM-DD (default: today)

A module that did not run to its end counts as a failure, and so does a waiver that expired. The
status is 0 only if nothing remains to be done. report.sh gives the same output.
"""
import datetime
import getopt
import sys
import xml.etree.ElementTree as ET


def read_waivers(path):
    """Return {(module, test): (last day, reason)}."""
    waivers = {}
    with open(path, encoding="utf-8") as lines:
        for line in lines:
            if line.strip() and not line.startswith("#"):
                module, test, day, reason = line.split(None, 3)
                waivers[module, test] = day, reason.strip()
    return waivers


def explain(failure):
    """Return the message of a failure, and the last line of the details for a GoogleTest."""
    message = failure.get("message", "").replace("\r", "\n").split("\n")[0]
    trace = failure.findtext("StackTrace", "").strip().split("\n")
    return f"{message}: {trace[-1]}" if message.endswith(": Failure") else message


# [snippet:decide]
def decide(root, waivers, today):
    """Print one line per module and per problem; return the number of problems."""
    problems, kinds, used = [], {"pass": 0, "fail": 0, "waived": 0, "skipped": 0}, set()
    print(f"{'module':<32} {'tests':>6} {'pass':>6} {'fail':>5} {'skip':>5} {'seconds':>8}")
    for module in root.iter("Module"):
        name, tests, count = module.get("name"), 0, {"pass": 0, "fail": 0, "skipped": 0}
        for case in module.iter("TestCase"):
            for test in case.iter("Test"):
                label = f"{case.get('name')}#{test.get('name')}"
                result = test.get("result")
                result = result if result in ("pass", "fail") else "skipped"
                tests += 1
                count[result] += 1
                day, reason = waivers.get((name, label), ("", ""))
                if result == "pass" and day:
                    problems.append(f"USELESS  {name} {label}: it passes, remove the waiver")
                elif result == "fail" and day >= today:
                    problems.append(f"waived   {name} {label} until {day}: {reason}")
                    kinds["waived"] += 1
                    continue
                elif result == "fail":
                    line = f"FAIL     {name} {label}"
                    if day:
                        line = f"EXPIRED  {name} {label} on {day}"
                    problems.append(f"{line}: {explain(test.find('Failure'))}")
                kinds[result] += 1
        print(f"{name:<32} {tests:>6} {count['pass']:>6} {count['fail']:>5} "
              f"{count['skipped']:>5} {int(module.get('runtime')) / 1000:>8.1f}")
        if module.get("done") != "true":
            reason = module.find("Reason")
            text = "no reason given" if reason is None else reason.get("message").split("\n")[0]
            problems.append(f"NOT RUN  {name}: {text}")
    if root.find("Module") is None:
        problems.append("NOT RUN  no module at all")
# [/snippet]
    if problems:
        print(*problems, sep="\n")
    bad = sum(not line.startswith("waived") for line in problems)
    print(", ".join(f"{number} {kind}" for kind, number in kinds.items()), end="; ")
    print(f"{bad} problems" if bad else "ready")
    return bad


def main():
    """Read the options and the files."""
    try:
        options, files = getopt.getopt(sys.argv[1:], "hw:d:")
    except getopt.GetoptError as error:
        sys.exit(f"report: {error}")
    options = dict(options)
    if "-h" in options:
        sys.exit(__doc__)
    waivers = read_waivers(options["-w"]) if "-w" in options else {}
    today = options.get("-d", datetime.date.today().isoformat())
    root = ET.parse(files[0] if files else "test_result.xml").getroot()
    print(f"{root.get('suite_name')} {root.get('suite_version')}, plan {root.get('suite_plan')}")
    sys.exit(1 if decide(root, waivers, today) else 0)


if __name__ == "__main__":
    main()

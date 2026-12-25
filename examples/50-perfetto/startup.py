#!/usr/bin/env python3
"""startup.py - explain the first application start of a Perfetto trace.

Usage: startup.py TRACE

The questions are in startup.sql; trace_processor answers them; this program presents the answers.
TRACE_PROCESSOR gives the path of trace_processor_shell (default: the one of get-tools.sh).
"""
import csv
import os
import pathlib
import subprocess
import sys

TITLES = {'state': 'State of the main thread', 'section': 'Sections of the application',
          'wait': 'Longest waits', 'binder': 'Binder calls of the main thread'}


def query(trace):
    """Run the SQL file on the trace and return one dictionary per row."""
    here = pathlib.Path(__file__).resolve().parent
    work = os.environ.get('AA_WORK', os.path.expanduser('~/android-lab'))
    tool = os.environ.get('TRACE_PROCESSOR', f'{work}/tools/perfetto/trace_processor_shell')
    answer = subprocess.run([tool, 'query', '--quiet', '--format', 'csv', '-f', here / 'startup.sql', trace],
                            check=True, capture_output=True, text=True).stdout
    tables = [part for part in answer.split('\n\n') if part.strip()]      # one table per SELECT
    return [row for table in tables for row in csv.DictReader(table.strip().splitlines())]


def main():
    """Print the start, then one block per question."""
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    rows = query(sys.argv[1])
    start = next((row for row in rows if row['kind'] == 'start'), None)
    if not start:
        sys.exit('startup: no application start in this trace')
    total = float(start['ms'])
    print(f'{start["what"]}: {start["detail"]} start, {total:.1f} ms')
    for kind, title in TITLES.items():
        print(f'{title}:')
        for row in (row for row in rows if row['kind'] == kind):
            what = row['what'].split('::')
            name = ' '.join(['::'.join(what[-2:]).rsplit('.', 1)[-1], row['detail']]).strip()
            print(f'  {float(row["ms"]):7.1f} ms {100 * float(row["ms"]) / total:3.0f}% '
                  f'{int(row["n"]):4} x  {name}')


if __name__ == '__main__':
    main()

"""longest.py: Python, run by the official CPython for Android inside the process."""


# [snippet:python]
def longest(limit):
    """Return start * 1000 + steps for the longest chain that starts below limit."""
    best = most = 0
    for start in range(1, limit):
        n, steps = start, 0
        while n != 1:
            n = 3 * n + 1 if n % 2 else n // 2
            steps += 1
        if steps > most:
            best, most = start, steps
    return best * 1000 + most
# [/snippet]

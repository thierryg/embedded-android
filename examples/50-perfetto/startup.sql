-- startup.sql - where did the time of the first application start of the trace go?
INCLUDE PERFETTO MODULE android.startup.startups;
INCLUDE PERFETTO MODULE android.binder;

-- The start and its main thread.
CREATE PERFETTO TABLE start AS
SELECT s.package, s.startup_type, s.ts, s.dur, s.ts_end, t.utid, p.upid
FROM android_startups s
JOIN android_startup_processes p USING (startup_id)
JOIN thread t ON t.upid = p.upid AND t.is_main_thread
ORDER BY s.ts LIMIT 1;

SELECT 'start' AS kind, package AS what, startup_type AS detail, 1 AS n, printf('%.1f', dur / 1e6) AS ms FROM start;

-- [snippet:states]
-- What did the main thread do? Running: on a processor. R, R+: ready, but the processors are busy.
-- S: waits for a message, a lock, an answer. D: waits for the storage or for the kernel.
SELECT 'state' AS kind, state AS what, '' AS detail, count(*) AS n, printf('%.1f', sum(st.dur) / 1e6) AS ms
FROM start JOIN thread_state st USING (utid)
WHERE st.ts >= start.ts AND st.ts < start.ts_end
GROUP BY state ORDER BY sum(st.dur) DESC;
-- [/snippet]

-- Sections of the application itself.
SELECT 'section' AS kind, sl.name AS what, '' AS detail, count(*) AS n, printf('%.1f', sum(sl.dur) / 1e6) AS ms
FROM start JOIN thread_track tt USING (utid) JOIN slice sl ON sl.track_id = tt.id
WHERE sl.name GLOB 'opal:*' GROUP BY sl.name ORDER BY sum(sl.dur) DESC;

-- [snippet:waits]
-- The longest waits, and who ended them: the thread that made the main thread ready again.
SELECT 'wait' AS kind,
    coalesce((SELECT sl.name FROM slice sl JOIN thread_track tt ON tt.id = sl.track_id
              WHERE tt.utid = st.utid AND sl.ts <= st.ts AND sl.ts + sl.dur >= st.ts + st.dur
              ORDER BY sl.depth DESC LIMIT 1), '(no section)') AS what,
    'woken by ' || coalesce(waker.name, '?') || ' of ' || coalesce(owner.name, 'the kernel') AS detail,
    1 AS n, printf('%.1f', st.dur / 1e6) AS ms
FROM start JOIN thread_state st USING (utid)
LEFT JOIN thread_state next ON next.utid = st.utid AND next.ts = st.ts + st.dur
LEFT JOIN thread waker ON waker.utid = next.waker_utid
LEFT JOIN process owner ON owner.upid = waker.upid
WHERE st.ts >= start.ts AND st.ts < start.ts_end AND st.state IN ('S', 'D')
ORDER BY st.dur DESC LIMIT 5;
-- [/snippet]

-- Binder calls of the main thread, by method.
SELECT 'binder' AS kind, replace(aidl_name, '::server', '') AS what, 'in ' || server_process AS detail,
    count(*) AS n, printf('%.1f', sum(client_dur) / 1e6) AS ms
FROM start JOIN android_binder_txns b ON b.client_utid = start.utid
WHERE b.client_ts >= start.ts AND b.client_ts < start.ts_end AND aidl_name IS NOT NULL
GROUP BY aidl_name, server_process ORDER BY sum(client_dur) DESC LIMIT 5;

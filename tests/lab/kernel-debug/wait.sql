-- wait.sql - first version of the query of the waits of the main thread.
-- Used by: ch. 50; became 50-perfetto/startup.sql.
INCLUDE PERFETTO MODULE android.startup.startups;
CREATE PERFETTO TABLE main_thread AS
SELECT s.ts, s.dur, s.ts_end, t.utid, p.upid FROM android_startups s JOIN android_startup_processes p USING (startup_id)
JOIN thread t ON t.upid = p.upid AND t.is_main_thread;
SELECT (st.ts-m.ts)/1e6 AS at_ms, st.dur/1e6 AS ms, st.state,
 (SELECT group_concat(name,' > ') FROM (SELECT s.name, s.depth FROM slice s JOIN thread_track tt ON tt.id=s.track_id WHERE tt.utid=st.utid AND s.ts<=st.ts AND s.ts+s.dur>=st.ts+st.dur ORDER BY depth)) AS inside,
 wt.name AS waker, wp.name AS waker_process
FROM main_thread m JOIN thread_state st USING(utid)
LEFT JOIN thread_state n ON n.utid=st.utid AND n.ts=st.ts+st.dur
LEFT JOIN thread wt ON wt.utid=n.waker_utid LEFT JOIN process wp ON wp.upid=wt.upid
WHERE st.ts BETWEEN m.ts AND m.ts_end AND st.state IN ('S','D') ORDER BY st.dur DESC LIMIT 12;

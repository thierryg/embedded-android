-- tl.sql - time line of the start of the application, for the figure.
-- Used by: ch. 50, figure of the start.
INCLUDE PERFETTO MODULE android.startup.startups;
SELECT p.name proc, t.name thread, sl.name, sl.depth, round((sl.ts-s.ts)/1e6,1) at, round((sl.ts+sl.dur-s.ts)/1e6,1) until FROM android_startups s JOIN slice sl JOIN thread_track tt ON tt.id=sl.track_id JOIN thread t USING(utid) JOIN process p USING(upid)
WHERE p.name='org.example.opal.trace' AND (t.is_main_thread OR t.name='RenderThread') AND sl.dur>8e6 AND sl.depth<4 ORDER BY sl.ts;
SELECT round((min(st.ts)-s.ts)/1e6,1) first_run FROM android_startups s JOIN android_startup_processes USING(startup_id) JOIN thread t USING(upid) JOIN thread_state st USING(utid) WHERE t.is_main_thread;
SELECT round((sl.ts-s.ts)/1e6,1) at, round(sl.dur/1e6,1) ms, sl.name, t.name FROM android_startups s JOIN slice sl JOIN thread_track tt ON tt.id=sl.track_id JOIN thread t USING(utid) JOIN process p USING(upid) WHERE p.name='system_server' AND sl.name GLOB '*tartProc*' or sl.name glob 'Start proc*';

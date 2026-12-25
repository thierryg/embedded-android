/*
 * ReconcileJob.java - apply the policy: at once after the boot, then every day.
 */
package org.example.opal.apps;

import android.app.job.JobInfo;
import android.app.job.JobParameters;
import android.app.job.JobScheduler;
import android.app.job.JobService;
import android.content.ComponentName;
import android.content.Context;
import android.os.PersistableBundle;
import java.util.concurrent.TimeUnit;

public class ReconcileJob extends JobService {
    private static final int NOW = 1, DAILY = 2;

    /* [snippet:jobs] */
    /** As soon as possible. After a failure, again after 30 s, 60 s, 120 s... */
    static void now(Context context, boolean boot) {
        PersistableBundle extras = new PersistableBundle();
        extras.putBoolean("boot", boot);
        schedule(context, new JobInfo.Builder(NOW, new ComponentName(context, ReconcileJob.class))
                .setExpedited(true)
                .setBackoffCriteria(TimeUnit.SECONDS.toMillis(30), JobInfo.BACKOFF_POLICY_EXPONENTIAL)
                .setExtras(extras));
    }

    /** Once a day, while the device charges: it finds what happened while our process was dead. */
    static void daily(Context context) {
        schedule(context, new JobInfo.Builder(DAILY, new ComponentName(context, ReconcileJob.class))
                .setPeriodic(TimeUnit.DAYS.toMillis(1)).setRequiresCharging(true));
    }
    /* [/snippet] */

    /** Give the job to the system. */
    private static void schedule(Context context, JobInfo.Builder job) {
        context.getSystemService(JobScheduler.class).schedule(job.build());
    }

    /** Work on the thread of the process, and tell the system when it is finished. */
    @Override
    public boolean onStartJob(JobParameters parameters) {
        AppsApplication app = AppsApplication.of(this);
        app.worker.execute(() -> {
            boolean complete = app.reconciler().run();
            if (complete && parameters.getExtras().getBoolean("boot")) app.reconciler().autostart();
            jobFinished(parameters, !complete);     // true: call me again later
        });
        return true;
    }

    /** Interrupted by the system: the plan is computed again at the next start. */
    @Override
    public boolean onStopJob(JobParameters parameters) {
        return true;
    }
}

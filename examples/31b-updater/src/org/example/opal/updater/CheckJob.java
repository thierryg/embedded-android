/*
 * CheckJob.java - the daily question to the server, at a moment chosen by the system.
 *
 * JobScheduler groups the wakeups of all applications, waits for the network that we ask for, and holds
 * the wake lock while the job runs. An alarm or a service would cost much more energy.
 */
package org.example.opal.updater;

import android.app.job.JobInfo;
import android.app.job.JobParameters;
import android.app.job.JobScheduler;
import android.app.job.JobService;
import android.content.ComponentName;
import android.content.Context;
import java.util.concurrent.TimeUnit;

public class CheckJob extends JobService {
    private static final int ID = 1;

    /* [snippet:schedule] */
    /**
     * Ask for one check a day. Scheduling the same number again replaces the job.
     *
     * The numbers belong to the UID, and all applications with android.uid.system share theirs:
     * without a namespace, another one could replace this job with its own number 1.
     */
    static void schedule(Context context) {
        JobInfo job = new JobInfo.Builder(ID, new ComponentName(context, CheckJob.class))
                .setPeriodic(TimeUnit.DAYS.toMillis(1), TimeUnit.HOURS.toMillis(6))
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_UNMETERED)
                .setRequiresBatteryNotLow(true)
                .build();
        context.getSystemService(JobScheduler.class).forNamespace("opal.updater").schedule(job);
    }
    /* [/snippet] */

    /** The conditions are met. The work continues on another thread: return true, then jobFinished(). */
    @Override
    public boolean onStartJob(JobParameters parameters) {
        UpdaterApplication.controller(this).check(getString(R.string.server),
                () -> jobFinished(parameters, false));
        return true;
    }

    /** The conditions are no longer met: nothing to undo, and the next period is enough. */
    @Override
    public boolean onStopJob(JobParameters parameters) {
        return false;
    }
}

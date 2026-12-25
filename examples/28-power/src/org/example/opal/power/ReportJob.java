/*
 * ReportJob.java - work that waits until the device is charging and nobody uses it.
 */
package org.example.opal.power;

import android.app.job.JobInfo;
import android.app.job.JobParameters;
import android.app.job.JobScheduler;
import android.app.job.JobService;
import android.content.ComponentName;
import android.content.Context;
import android.util.Log;

/** The body of the job. JobScheduler binds to it, then holds a wake lock in our name. */
public class ReportJob extends JobService {
    static final String TAG = "OpalPower";
    static final int ID = 28;

    // [snippet:job]
    /** Describes the work: what it needs, not when it runs. */
    static void schedule(Context context) {
        JobInfo job = new JobInfo.Builder(ID, new ComponentName(context, ReportJob.class))
                .setRequiresCharging(true)
                .setRequiresDeviceIdle(true)
                .setPersisted(false) // true survives a reboot; it needs RECEIVE_BOOT_COMPLETED
                .build();
        int result = context.getSystemService(JobScheduler.class).schedule(job);
        Log.i(TAG, "scheduled " + (result == JobScheduler.RESULT_SUCCESS));
    }

    /** Runs on the main thread. True: the work goes on elsewhere, jobFinished() will end it. */
    @Override
    public boolean onStartJob(JobParameters params) {
        new Thread(() -> {
            Log.i(TAG, "job " + params.getJobId() + " running, bucket " + bucket());
            jobFinished(params, false /* no retry */);
        }).start();
        return true;
    }

    /** A constraint is no longer satisfied: stop now. True: run again later. */
    @Override
    public boolean onStopJob(JobParameters params) {
        Log.i(TAG, "job stopped, reason " + params.getStopReason());
        return true;
    }
    // [/snippet]

    /** The standby bucket of this application, as UsageStatsManager sees it. */
    private int bucket() {
        return getSystemService(android.app.usage.UsageStatsManager.class).getAppStandbyBucket();
    }
}

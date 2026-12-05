// SPDX-License-Identifier: MIT
package com.example.sintersmoke;

import android.app.Activity;
import android.net.Uri;
import android.os.Bundle;
import android.system.Os;
import android.util.Log;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.charset.StandardCharsets;

public final class MainActivity extends Activity {
    private static final String TAG = "SinterSmoke";

    static {
        System.loadLibrary("sintersmoke");
    }

    private native long nativeRun();

    private native long nativeThreadCost(long n);

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        if (getIntent().getBooleanExtra("limit", false)) {
            runLimitTest(getIntent().getIntExtra("threadLimit", 16));
            return;
        }
        if (getIntent().getBooleanExtra("bench", false)) {
            runBench();
            return;
        }
        String result = "FAIL unknown";
        long rc = -1;
        try {
            File ca = new File(getFilesDir(), "ca.pem");
            copyAsset("ca.pem", ca);
            File fileDoc = new File(getFilesDir(), "file-doc.txt");
            writeFile(fileDoc, "file-hello");

            Os.setenv("SINTER_SMOKE_CA", ca.getAbsolutePath(), true);
            Os.setenv("SINTER_SMOKE_FILE_URI", Uri.fromFile(fileDoc).toString(), true);
            Os.setenv("SINTER_SMOKE_CONTENT_URI",
                    "content://com.example.sintersmoke.docs/smoke-doc.txt", true);

            rc = nativeRun();
            result = rc == 0 ? "OK" : "FAIL rc=" + rc;
        } catch (Throwable t) {
            Log.e(TAG, "smoke crashed", t);
            result = "FAIL exception=" + t;
        } finally {
            try {
                writeFile(new File(getFilesDir(), "smoke-result.txt"), result);
            } catch (Throwable ignored) {
                // The driver also inspects logcat.
            }
            Log.i(TAG, "SMOKE_RESULT " + result);
            finish();
        }
    }

    private void runLimitTest(int limit) {
        try {
            Os.setenv("SINTER_ANDROID_ASYNC_THREADS", Integer.toString(limit), true);
            // One more task than the gate allows must abort with
            // error[E_ANDROID_ASYNC_THREADS] instead of exhausting threads.
            nativeThreadCost(limit + 8);
        } catch (Throwable t) {
            Log.e(TAG, "limit test returned", t);
        }
        finish();
    }

    private void runBench() {
        StringBuilder out = new StringBuilder("BENCH\n");
        try {
            long[] counts = {1, 8, 16, 32, 64, 128};
            for (long n : counts) {
                int before = countThreads();
                long t0 = System.nanoTime();
                long peak = nativeThreadCost(n);
                long ms = (System.nanoTime() - t0) / 1_000_000L;
                out.append("n=").append(n)
                        .append(" threads=").append(peak)
                        .append(" delta=").append(peak - before)
                        .append(" ms=").append(ms).append('\n');
            }
            out.append("BENCH_OK");
        } catch (Throwable t) {
            out.append("BENCH_FAIL ").append(t);
        }
        try {
            writeFile(new File(getFilesDir(), "bench-result.txt"), out.toString());
        } catch (Throwable ignored) {
            // The driver also inspects logcat.
        }
        Log.i(TAG, out.toString().replace('\n', '|'));
        finish();
    }

    private static int countThreads() {
        try (java.io.BufferedReader r = new java.io.BufferedReader(
                new java.io.FileReader("/proc/self/status"))) {
            String line;
            while ((line = r.readLine()) != null) {
                if (line.startsWith("Threads:")) {
                    return Integer.parseInt(line.substring(8).trim());
                }
            }
        } catch (Throwable ignored) {
        }
        return -1;
    }

    private void copyAsset(String name, File target) throws Exception {
        try (InputStream in = getAssets().open(name);
             OutputStream out = new FileOutputStream(target)) {
            byte[] buf = new byte[8192];
            int n;
            while ((n = in.read(buf)) > 0) {
                out.write(buf, 0, n);
            }
        }
    }

    private static void writeFile(File target, String text) throws Exception {
        try (OutputStream out = new FileOutputStream(target)) {
            out.write(text.getBytes(StandardCharsets.UTF_8));
        }
    }
}

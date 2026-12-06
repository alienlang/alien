package android.content;

import android.content.res.Resources;

/** Minimal compile/test stub for off-SDK JVM tests of AndroidWave3ImageLoader. */
public class Context {
    private final Resources resources = new Resources();

    public Context getApplicationContext() {
        return this;
    }

    public String getPackageName() {
        return "com.alien.test";
    }

    public Resources getResources() {
        return resources;
    }
}

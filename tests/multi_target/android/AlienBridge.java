/* tests/multi_target/android/AlienBridge.java -- Java side of the JNI bridge (jni_bridge.aln + the Alien --lib object
 * linked into libalien_jni_test.so). Loads the library with System.loadLibrary, checks compute(1) == 227 and
 * sum16() == 136, then calls compute concurrently from 4 java.lang.Thread workers (20 calls each). Runs on a host JVM
 * (android_ndk_test.aln) and, dexed with d8, on Android ART:
 *   adb push AlienBridge.dex libalien_jni_test.so /data/local/tmp/
 *   adb shell 'cd /data/local/tmp && LD_LIBRARY_PATH=. dalvikvm -Djava.library.path=. -cp AlienBridge.dex \
 *     com.example.AlienBridge'
 * (or: app_process -Djava.class.path=AlienBridge.dex /data/local/tmp com.example.AlienBridge). Prints
 * ALIENBRIDGE:PASS and exits 0 on success. */
package com.example;

public final class AlienBridge {
  static native long compute(long n);

  static native long sum16();

  private AlienBridge() {}

  public static void main(String[] args) throws InterruptedException {
    System.loadLibrary("alien_jni_test");
    long a = compute(1);
    long s = sum16();
    final int[] bad = new int[1];
    Thread[] ts = new Thread[4];
    for (int i = 0; i < 4; i++) {
      final long base = i * 100L;
      ts[i] = new Thread(new Runnable() {
        public void run() {
          for (long r = 0; r < 20; r++) {
            if (compute(base + r) != 215 + 12 * (base + r)) {
              synchronized (bad) {
                bad[0]++;
              }
            }
          }
        }
      });
      ts[i].start();
    }
    for (Thread t : ts) t.join();
    boolean ok = a == 227 && s == 136 && bad[0] == 0;
    System.out.println("ALIENBRIDGE:compute=" + a + " sum16=" + s + " threaded_bad=" + bad[0]);
    System.out.println(ok ? "ALIENBRIDGE:PASS" : "ALIENBRIDGE:FAIL");
    System.exit(ok ? 0 : 1);
  }
}

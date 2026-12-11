// ext/game/android/java/org/alienlang/games/AlienGamesActivity.java
// Native Android OpenGL ES 3.0 + AudioTrack + Touch Host for AlienGames (zero WebView).
package org.alienlang.games;

import android.app.Activity;
import android.media.AudioAttributes;
import android.media.AudioFormat;
import android.media.AudioTrack;
import android.opengl.GLSurfaceView;
import android.os.Bundle;
import android.view.MotionEvent;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import javax.microedition.khronos.egl.EGLConfig;
import javax.microedition.khronos.opengles.GL10;

public final class AlienGamesActivity extends Activity implements GLSurfaceView.Renderer {
    static { System.loadLibrary("alien_game_jni"); }

    private GLSurfaceView glView;
    private final Object audioLock = new Object();
    private final Object glLock = new Object();
    private AudioTrack audioTrack;
    private long glHandle = 0;
    private final byte[] agin = new byte[64];
    private final short[] sfxPcm = new short[2048];
    private volatile float ptrX = 195f, ptrY = 620f;
    private volatile boolean ptrDown = false;
    private volatile int activeGame = 2; // 0=Hyperion 3D, 1=Aether Drift 3D, 2=Void Sentinel 3D
    private int viewW = 390, viewH = 844;
    private long tick = 0;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        glView = new GLSurfaceView(this);
        glView.setEGLContextClientVersion(3);
        glView.setEGLConfigChooser(8, 8, 8, 8, 16, 0);
        glView.setRenderer(this);
        glView.setRenderMode(GLSurfaceView.RENDERMODE_CONTINUOUSLY);
        setContentView(glView);
        initAudio();
    }

    private void initAudio() {
        int sr = 44100;
        int minBuf = AudioTrack.getMinBufferSize(sr, AudioFormat.CHANNEL_OUT_MONO, AudioFormat.ENCODING_PCM_16BIT);
        int bufBytes = Math.max(minBuf > 0 ? minBuf : 0, sfxPcm.length * 2);
        synchronized (audioLock) {
            try {
                AudioTrack track = new AudioTrack.Builder()
                    .setAudioAttributes(new AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_GAME)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
                    .setAudioFormat(new AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(sr)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build())
                    .setBufferSizeInBytes(bufBytes)
                    .setTransferMode(AudioTrack.MODE_STREAM).build();
                if (track.getState() == AudioTrack.STATE_INITIALIZED) {
                    track.play();
                    audioTrack = track;
                } else {
                    track.release();
                }
            } catch (RuntimeException ignored) {
                audioTrack = null;
            }
        }
    }

    @Override
    public boolean onTouchEvent(MotionEvent ev) {
        int a = ev.getActionMasked();
        if (a == MotionEvent.ACTION_DOWN || a == MotionEvent.ACTION_MOVE) {
            ptrX = (ev.getX() / Math.max(1f, glView.getWidth())) * 390f;
            ptrY = (ev.getY() / Math.max(1f, glView.getHeight())) * 844f;
            ptrDown = true;
        } else if (a == MotionEvent.ACTION_UP || a == MotionEvent.ACTION_CANCEL) {
            ptrDown = false;
        }
        return true;
    }

    @Override
    public void onSurfaceCreated(GL10 gl, EGLConfig config) {
        int[] seeds = { 20263002, 20268001, 20269001 };
        AlienGameBridge.nativeBoot(seeds[Math.floorMod(activeGame, 3)], 390, 844);
        synchronized (glLock) {
            if (glHandle != 0) {
                AlienGameBridge.nativeGlDestroy(glHandle);
                glHandle = 0;
            }
            glHandle = AlienGameBridge.nativeGlInit();
        }
    }

    @Override
    public void onSurfaceChanged(GL10 gl, int width, int height) {
        viewW = Math.max(1, width);
        viewH = Math.max(1, height);
    }

    @Override
    public void onDrawFrame(GL10 gl) {
        tick++;
        ByteBuffer bb = ByteBuffer.wrap(agin).order(ByteOrder.LITTLE_ENDIAN);
        for (int i = 0; i < 64; i++) agin[i] = 0;
        bb.putInt(0, 0x4E494741); // "AGIN"
        agin[4] = 1;
        bb.putInt(8, ptrDown ? 16 : (((tick % 90) < 45) ? 8 : 4));
        bb.putInt(12, ((tick % 18) == 0) ? 16 : 0);
        bb.putFloat(16, ptrDown ? ptrX : (195f + (float)Math.sin(tick * 0.05) * 90f));
        bb.putFloat(20, ptrY);
        bb.putInt(24, ptrDown ? 1 : 0);
        bb.putInt(28, 390);
        bb.putInt(32, 844);
        bb.putInt(36, 65536);
        byte[] agdl = AlienGameBridge.nativeStepAndRender(agin, 16667);
        if (agdl != null && agdl.length >= 40) {
            synchronized (glLock) {
                if (glHandle != 0) AlienGameBridge.nativeGlDrawAgdl(glHandle, agdl, viewW, viewH);
            }
            int sfx = scanFirstSfx(agdl);
            if (sfx > 0) {
                AlienGameBridge.nativeSynthSfxPcm(Math.min(32, sfx), 44100, sfxPcm);
                synchronized (audioLock) {
                    if (audioTrack != null && audioTrack.getPlayState() == AudioTrack.PLAYSTATE_PLAYING) {
                        audioTrack.write(sfxPcm, 0, sfxPcm.length, AudioTrack.WRITE_NON_BLOCKING);
                    }
                }
            }
        }
    }

    private static int scanFirstSfx(byte[] dl) {
        if (dl == null || dl.length < 40) return 0;
        ByteBuffer bb = ByteBuffer.wrap(dl).order(ByteOrder.LITTLE_ENDIAN);
        if (bb.getInt(0) != 0x4C444741) return 0; // "AGDL"
        int total = bb.getInt(12);
        if (total < 40 || total > dl.length) return 0;
        int cmds = bb.getInt(8);
        if (cmds <= 0) return 0;
        if (cmds > 4096) cmds = 4096;
        int off = 40;
        for (int i = 0; i < cmds && off + 4 <= total; i++) {
            int hdr = bb.getInt(off), op = hdr & 255, a = (hdr >>> 8) & 255, b = (hdr >>> 16) & 65535;
            if (op == 10 && off + 20 <= total && a > 0) return a;
            if (op == 1) off += 8; else if (op == 2 || op == 4 || op == 8) off += 28;
            else if (op == 3) off += 24; else if (op == 5) off += 32;
            else if (op == 6) { if (b > 128) break; off += 24 + ((b + 3) & ~3); }
            else if (op == 7 || op == 10 || op == 12) off += 20;
            else if (op == 9) off += 36; else if (op == 11) off += 12; else break;
        }
        return 0;
    }

    @Override
    protected void onPause() {
        super.onPause();
        if (glView != null) {
            final long expected;
            synchronized (glLock) {
                expected = glHandle;
            }
            if (expected != 0) {
                glView.queueEvent(() -> {
                    synchronized (glLock) {
                        if (glHandle == expected && glHandle != 0) {
                            AlienGameBridge.nativeGlDestroy(glHandle);
                            glHandle = 0;
                        }
                    }
                });
            }
            glView.onPause();
        }
        synchronized (audioLock) { if (audioTrack != null) audioTrack.pause(); }
    }

    @Override
    protected void onResume() {
        super.onResume();
        synchronized (audioLock) { if (audioTrack != null) audioTrack.play(); }
        if (glView != null) glView.onResume();
    }

    @Override
    protected void onDestroy() {
        synchronized (audioLock) {
            if (audioTrack != null) { audioTrack.stop(); audioTrack.release(); audioTrack = null; }
        }
        super.onDestroy();
    }
}

final class AlienGameBridge {
    static native int nativeBoot(int seed, int vw, int vh);
    static native long nativeGlInit();
    static native void nativeGlDrawAgdl(long handle, byte[] agdl, int vw, int vh);
    static native void nativeGlDestroy(long handle);
    static native byte[] nativeStepAndRender(byte[] agin, int dtUs);
    static native byte[] nativeStepWithOvr(byte[] agin, byte[] agov, int dtUs);
    static native void nativeSynthSfxPcm(int sfxId, int sampleRate, short[] pcmOut);
}

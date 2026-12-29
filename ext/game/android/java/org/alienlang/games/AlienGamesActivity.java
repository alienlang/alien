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

    private static final int SR = 44100;
    private static final int[] SEEDS = { 20263002, 20268001, 20269001 };

    private GLSurfaceView glView;
    private final Object audioLock = new Object(), glLock = new Object();
    private AudioTrack audioTrack;
    private long glHandle;
    private final ByteBuffer agin = ByteBuffer.allocate(64).order(ByteOrder.LITTLE_ENDIAN)
        .putInt(0, 0x4E494741).putInt(4, 1).putInt(28, 390).putInt(32, 844).putInt(36, 65536); // "AGIN"
    private final short[] sfxPcm = new short[2048];
    private volatile float ptrX = 195f, ptrY = 620f;
    private volatile boolean ptrDown;
    private volatile int activeGame = 2; // 0=Hyperion 3D, 1=Aether Drift 3D, 2=Void Sentinel 3D
    private int viewW = 390, viewH = 844;
    private long tick;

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
        int bufBytes = Math.max(AudioTrack.getMinBufferSize(SR, AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT), sfxPcm.length * 2);
        synchronized (audioLock) {
            try {
                AudioTrack track = new AudioTrack.Builder()
                    .setAudioAttributes(new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_GAME)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
                    .setAudioFormat(new AudioFormat.Builder().setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setSampleRate(SR).setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build())
                    .setBufferSizeInBytes(bufBytes).setTransferMode(AudioTrack.MODE_STREAM).build();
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
        AlienGameBridge.nativeBoot(SEEDS[Math.floorMod(activeGame, 3)], 390, 844);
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
        agin.putInt(8, ptrDown ? 16 : (((tick % 90) < 45) ? 8 : 4));
        agin.putInt(12, ((tick % 18) == 0) ? 16 : 0);
        agin.putFloat(16, ptrDown ? ptrX : (195f + (float)Math.sin(tick * 0.05) * 90f));
        agin.putFloat(20, ptrY);
        agin.putInt(24, ptrDown ? 1 : 0);
        byte[] agdl = AlienGameBridge.nativeStepAndRender(agin.array(), 16667);
        if (agdl == null || agdl.length < 40) return;
        synchronized (glLock) {
            if (glHandle != 0) AlienGameBridge.nativeGlDrawAgdl(glHandle, agdl, viewW, viewH);
        }
        int sfx = scanFirstSfx(agdl);
        if (sfx <= 0) return;
        AlienGameBridge.nativeSynthSfxPcm(sfx, SR, sfxPcm);
        synchronized (audioLock) {
            if (audioTrack != null && audioTrack.getPlayState() == AudioTrack.PLAYSTATE_PLAYING) {
                audioTrack.write(sfxPcm, 0, sfxPcm.length, AudioTrack.WRITE_NON_BLOCKING);
            }
        }
    }

    private static int scanFirstSfx(byte[] dl) {
        ByteBuffer bb = ByteBuffer.wrap(dl).order(ByteOrder.LITTLE_ENDIAN);
        int total = bb.getInt(12), cmds = Math.min(bb.getInt(8), 4096);
        if (bb.getInt(0) != 0x4C444741 || total < 40 || total > dl.length || cmds <= 0) return 0; // "AGDL"
        for (int i = 0, off = 40; i < cmds && off + 4 <= total; i++) {
            int hdr = bb.getInt(off), op = hdr & 255, a = (hdr >>> 8) & 255, b = (hdr >>> 16) & 65535;
            int step = op == 6 ? (b > 128 ? 0 : 24 + ((b + 3) & ~3))
                : op > 12 ? 0 : (int)((0x5359750876720L >>> (op * 4)) & 15) * 4;
            if (step == 0 || off + step > total) break;
            if (op == 10 && a > 0) return a;
            off += step;
        }
        return 0;
    }

    @Override
    protected void onPause() {
        super.onPause();
        if (glView != null) {
            final long expected;
            synchronized (glLock) { expected = glHandle; }
            if (expected != 0) {
                glView.queueEvent(() -> {
                    synchronized (glLock) {
                        if (glHandle == expected) {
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

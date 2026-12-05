package com.alien.mobile;

import java.nio.ByteBuffer;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.CharsetDecoder;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

/**
 * Complete Phase 0 wire protocol constants, LazyList geometry math, and
 * unsigned-safe little-endian codecs mirroring ext/mobile/core/am_protocol.h.
 */
public final class AmProtocol {
    private AmProtocol() {}

    /* ===================================================================== */
    /* Status and Error Codes                                                */
    /* ===================================================================== */

    public static final int AM_OK                     =  0;
    public static final int AM_STATUS_MEASURE_PENDING =  1;
    public static final int AM_STATUS_PATCH_PENDING   =  2;

    public static final int AM_ERR_INVALID            = -1;
    public static final int AM_ERR_OVERFLOW           = -2;
    public static final int AM_ERR_DIV_ZERO           = -3;
    public static final int AM_ERR_SHIFT              = -4;
    public static final int AM_ERR_FUEL               = -5;
    public static final int AM_ERR_STACK              = -6;
    public static final int AM_ERR_OOM                = -7;
    public static final int AM_ERR_FRAME_LIMIT        = -8;
    public static final int AM_ERR_STATE_TOO_LARGE    = -9;
    public static final int AM_ERR_SCHEMA_MISMATCH    = -10;
    public static final int AM_ERR_VIEWPORT_ROWS      = -11;
    public static final int AM_ERR_NO_ROW_RENDERER    = -12;
    public static final int AM_ERR_DUP_KEY            = -13;
    public static final int AM_ERR_MEASURE_LIMIT      = -14;
    public static final int AM_ERR_MEASURE_ENV        = -15;
    public static final int AM_ERR_PENDING            = -16;
    public static final int AM_ERR_EFFECTS_PENDING    = -17;
    public static final int AM_ERR_EPOCH_EXHAUSTED    = -18;
    public static final int AM_ERR_EFFECT_CAP         = -19;
    public static final int AM_ERR_WRONG_THREAD       = -20;
    public static final int AM_ERR_BUSY               = -21;
    public static final int AM_ERR_VERIFY             = -22;
    public static final int AM_ERR_CAP_DENIED         = -23;
    public static final int AM_ERR_UTF8               = -24;
    public static final int AM_ERR_POLICY_DENIED      = -25;
    public static final int AM_ERR_DISPATCH_FAILED    = -26;
    public static final int AM_ERR_PAYLOAD_TOO_LARGE  = -27;
    public static final int AM_ERR_AUTH               = -28;
    public static final int AM_ERR_RELOAD_SEQ         = -29;

    /* Host-side event rejection (matches iOS AM_IOS_ERR_STALE_EVENT) */
    public static final int AM_ERR_STALE_EVENT        = -102;

    /* Abort reasons */
    public static final int AM_ABORT_VALIDATION       = 1;
    public static final int AM_ABORT_HOST_RESET       = 2;

    /* ===================================================================== */
    /* Normative Limits                                                      */
    /* ===================================================================== */

    public static final int  AM_Q4_UNIT               = 16;
    public static final int  AM_Q4_COORD_MIN          = -536870912; /* -2^29 */
    public static final int  AM_Q4_COORD_MAX          =  536870911; /*  2^29 - 1 */
    public static final int  AM_MAX_CHILDREN          = 65536;
    public static final int  AM_MAX_TREE_DEPTH        = 256;
    public static final int  AM_MAX_PRESENT_DEPTH     = 8;
    public static final long AM_MAX_LAZY_TOTAL        = 16777216L;  /* 2^24 */
    public static final int  AM_LAZY_ITEM_H_MIN       = 16;
    public static final int  AM_LAZY_ITEM_H_MAX       = 65536;
    public static final int  AM_MAX_LAZY_ROWS         = 256;
    public static final int  AM_SCALE_Q4_MIN          = 16;
    public static final int  AM_SCALE_Q4_MAX          = 128;
    public static final long AM_PHYS_SCROLL_MAX_PX    = 4194304L;
    public static final long AM_WINDOW_SPAN_MAX_PX    = 2097152L;

    public static final int  AM_PATCH_BUF_BYTES       = 4 * 1024 * 1024;
    public static final int  AM_EFFECT_BUF_BYTES      = 256 * 1024;
    public static final int  AM_EVENT_BUF_MAX_BYTES   = 1024 * 1024;
    public static final int  AM_STR_MAX_BYTES         = 65535;
    public static final int  AM_MAX_PATCH_OPS         = 65536;
    public static final int  AM_MAX_EVENTS_PER_BATCH  = 1024;
    public static final int  AM_MAX_EFFECTS_LIVE      = 256;
    public static final int  AM_MAX_MEASURE_BATCH     = 512;
    public static final long AM_ROLLOVER_LIMIT        = 0xFFFFFF00L;

    /* ===================================================================== */
    /* Wire Magics (LE u32) and Header Sizes                                 */
    /* ===================================================================== */

    public static final int AM_MAGIC_AMBP             = 0x50424D41; /* "AMBP" */
    public static final int AM_MAGIC_AMEV             = 0x56454D41; /* "AMEV" */
    public static final int AM_MAGIC_AMEF             = 0x46454D41; /* "AMEF" */
    public static final int AM_MAGIC_AMMQ             = 0x514D4D41; /* "AMMQ" */
    public static final int AM_MAGIC_AMMR             = 0x524D4D41; /* "AMMR" */
    public static final int AM_MAGIC_AMST             = 0x54534D41; /* "AMST" */
    public static final int AM_MAGIC_AMBC             = 0x43424D41; /* "AMBC" */

    public static final int AM_PROTO_VERSION          = 1;
    public static final int AM_AMBP_HDR_SIZE          = 20;
    public static final int AM_AMEV_HDR_SIZE          = 20;
    public static final int AM_AMEV_REC_HDR_SIZE      = 44;
    public static final int AM_AMEF_HDR_SIZE          = 16;
    public static final int AM_AMMQ_HDR_SIZE          = 24;
    public static final int AM_AMMR_HDR_SIZE          = 24;

    /* AMBP flags */
    public static final int AMBP_FLAG_FULL_RESET      = 0x0001;

    /* AMEV flags */
    public static final int AM_EV_FLAG_REQUEST_RESET    = 0x0001;
    public static final int AM_EV_FLAG_QUARANTINE_ASYNC = 0x0002;

    /* ===================================================================== */
    /* View Kinds, Presentation Kinds, Opcodes, Props, Events, Effects       */
    /* ===================================================================== */

    public static final int VIEW_BOX                  = 0;
    public static final int VIEW_VSTACK               = 1;
    public static final int VIEW_HSTACK               = 2;
    public static final int VIEW_ZSTACK               = 3;
    public static final int VIEW_TEXT                 = 4;
    public static final int VIEW_BUTTON               = 5;
    public static final int VIEW_TEXT_FIELD           = 6;
    public static final int VIEW_IMAGE                = 7;
    public static final int VIEW_SCROLL_VIEW          = 8;
    public static final int VIEW_LAZY_LIST            = 9;
    public static final int VIEW_TOGGLE               = 10;
    public static final int VIEW_SPACER               = 11;
    public static final int VIEW_KIND_COUNT           = 12;

    public static final int PRES_NAV                  = 1;
    public static final int PRES_SHEET                = 2;
    public static final int PRES_ALERT                = 3;

    /* AMBP v1 opcodes */
    public static final int OP_CREATE                 = 0x01;
    public static final int OP_SET_ROOT               = 0x02;
    public static final int OP_PRESENT_STACK          = 0x03;
    public static final int OP_REMOVE_CHILD           = 0x04;
    public static final int OP_DESTROY                = 0x05;
    public static final int OP_MOVE_CHILD             = 0x06;
    public static final int OP_INSERT_CHILD           = 0x07;
    public static final int OP_SET_PROP_I32           = 0x08;
    public static final int OP_SET_PROP_STR           = 0x09;
    public static final int OP_UNSET_PROP             = 0x0A;
    public static final int OP_BIND_EVENT             = 0x0B;
    public static final int OP_SET_FRAME              = 0x0C;
    public static final int OP_LIST_WINDOW            = 0x0D;
    public static final int OP_SCROLL_TO              = 0x0E;
    public static final int OP_SCROLL_RESTORE         = 0x0F;

    /* Scalar i32 props (1..17) */
    public static final int PROP_BG_RGBA              = 1;
    public static final int PROP_FG_RGBA              = 2;
    public static final int PROP_FONT_SIZE_Q4         = 3;
    public static final int PROP_FONT_WEIGHT          = 4;
    public static final int PROP_RADIUS_Q4            = 5;
    public static final int PROP_BORDER_W_Q4          = 6;
    public static final int PROP_BORDER_RGBA          = 7;
    public static final int PROP_OPACITY_Q8           = 8;
    public static final int PROP_Z_INDEX              = 9;
    public static final int PROP_CHECKED              = 10;
    public static final int PROP_ENABLED              = 11;
    public static final int PROP_CLIP                 = 12;
    public static final int PROP_TEXT_REV             = 13;
    public static final int PROP_MAX_LINES            = 14;
    public static final int PROP_TEXT_ALIGN           = 15;
    public static final int PROP_FIELD_ID             = 16;
    public static final int PROP_SCROLL_CONTENT_H     = 17;

    /* UTF-8 string props (100..105) */
    public static final int PROP_TEXT                 = 100;
    public static final int PROP_PLACEHOLDER          = 101;
    public static final int PROP_ASSET_ID             = 102;
    public static final int PROP_A11Y_LABEL           = 103;
    public static final int PROP_A11Y_ROLE            = 104;
    public static final int PROP_TEST_ID              = 105;

    /* Event kinds (wire 1..9 + host convenience constants) */
    public static final int EV_VIEWPORT               = 1;
    public static final int EV_TAP                    = 2;
    public static final int EV_LONG_PRESS             = 3;
    public static final int EV_TEXT_CHANGE            = 4;
    public static final int EV_TOGGLE                 = 5;
    public static final int EV_SCROLL                 = 6;
    public static final int EV_NAV_POP                = 7;
    public static final int EV_DISMISS_MODAL          = 7; /* Wire alias of EV_NAV_POP */
    public static final int EV_TIMER                  = 8;
    public static final int EV_EFFECT_RESULT          = 9;
    public static final int EV_KIND_MAX               = 9;
    public static final int EV_TEXT_SUBMIT            = 10; /* Host IME submit event */

    /* AMEF v1 effect kinds */
    public static final int EFF_TIMER                 = 1;
    public static final int EFF_LOG                   = 2;
    public static final int EFF_HAPTIC                = 3;
    public static final int EFF_HTTP                  = 4;
    public static final int EFF_STORAGE               = 5;

    /* Capability masks */
    public static final int CAP_NONE                  = 0x00000000;
    public static final int CAP_TIMER                 = 0x00000001;
    public static final int CAP_LOG                   = 0x00000002;
    public static final int CAP_HAPTIC                = 0x00000004;
    public static final int CAP_NET                   = 0x00000008;
    public static final int CAP_STORAGE               = 0x00000010;

    /* ===================================================================== */
    /* Classification & Validation Helpers                                   */
    /* ===================================================================== */

    public static boolean isValidViewKind(int kind) {
        return kind >= 0 && kind < VIEW_KIND_COUNT;
    }

    public static boolean isContainerKind(int kind) {
        return kind == VIEW_BOX
            || kind == VIEW_VSTACK
            || kind == VIEW_HSTACK
            || kind == VIEW_ZSTACK
            || kind == VIEW_SCROLL_VIEW
            || kind == VIEW_LAZY_LIST;
    }

    public static boolean isI32Prop(int propId) {
        return propId >= PROP_BG_RGBA && propId <= PROP_SCROLL_CONTENT_H;
    }

    public static boolean isStrProp(int propId) {
        return propId >= PROP_TEXT && propId <= PROP_TEST_ID;
    }

    public static int i32PropDefault(int propId) {
        switch (propId) {
            case PROP_BG_RGBA:          return 0;
            case PROP_FG_RGBA:          return 0x000000FF;
            case PROP_FONT_SIZE_Q4:     return 224; /* 14 pt */
            case PROP_FONT_WEIGHT:      return 400;
            case PROP_RADIUS_Q4:        return 0;
            case PROP_BORDER_W_Q4:      return 0;
            case PROP_BORDER_RGBA:      return 0;
            case PROP_OPACITY_Q8:       return 255;
            case PROP_Z_INDEX:          return 0;
            case PROP_CHECKED:          return 0;
            case PROP_ENABLED:          return 1;
            case PROP_CLIP:             return 0;
            case PROP_TEXT_REV:         return 0;
            case PROP_MAX_LINES:        return 0;
            case PROP_TEXT_ALIGN:       return 0;
            case PROP_FIELD_ID:         return 0;
            case PROP_SCROLL_CONTENT_H: return 0;
            default:                    return 0;
        }
    }

    public static boolean isValidI32PropValue(int propId, int val) {
        switch (propId) {
            case PROP_BG_RGBA:
            case PROP_FG_RGBA:
            case PROP_BORDER_RGBA:
            case PROP_TEXT_REV:
            case PROP_FIELD_ID:
            case PROP_Z_INDEX:
                return true;
            case PROP_FONT_SIZE_Q4:
                return val >= 16 && val <= 4096;
            case PROP_FONT_WEIGHT:
                return val >= 100 && val <= 900;
            case PROP_RADIUS_Q4:
            case PROP_BORDER_W_Q4:
                return val >= 0 && val <= AM_Q4_COORD_MAX;
            case PROP_OPACITY_Q8:
                return val >= 0 && val <= 255;
            case PROP_CHECKED:
            case PROP_ENABLED:
            case PROP_CLIP:
                return val == 0 || val == 1;
            case PROP_MAX_LINES:
                return val >= 0 && val <= 65535;
            case PROP_TEXT_ALIGN:
                return val >= 0 && val <= 2;
            case PROP_SCROLL_CONTENT_H:
                return val >= 0 && val <= AM_Q4_COORD_MAX;
            default:
                return false;
        }
    }

    public static String viewKindName(int kind) {
        switch (kind) {
            case VIEW_BOX:         return "BOX";
            case VIEW_VSTACK:      return "VSTACK";
            case VIEW_HSTACK:      return "HSTACK";
            case VIEW_ZSTACK:      return "ZSTACK";
            case VIEW_TEXT:        return "TEXT";
            case VIEW_BUTTON:      return "BUTTON";
            case VIEW_TEXT_FIELD:  return "TEXT_FIELD";
            case VIEW_IMAGE:       return "IMAGE";
            case VIEW_SCROLL_VIEW: return "SCROLL_VIEW";
            case VIEW_LAZY_LIST:   return "LAZY_LIST";
            case VIEW_TOGGLE:      return "TOGGLE";
            case VIEW_SPACER:      return "SPACER";
            default:               return "UNKNOWN(" + kind + ")";
        }
    }

    /* ===================================================================== */
    /* Shared LazyList Scale, Surface & Coverage Math (am_protocol.h parity) */
    /* ===================================================================== */

    public static long clampLong(long v, long lo, long hi) {
        if (v < lo) return lo;
        if (v > hi) return hi;
        return v;
    }

    public static long lazyMaxWindowSpanQ4(long displayScaleQ4) {
        return (AM_WINDOW_SPAN_MAX_PX * 256L) / displayScaleQ4;
    }

    public static long lazyPhysSurfaceQ4(long displayScaleQ4) {
        return 2L * lazyMaxWindowSpanQ4(displayScaleQ4);
    }

    public static int lazyMaxRows(long displayScaleQ4, int itemHQ4) {
        long span = lazyMaxWindowSpanQ4(displayScaleQ4);
        long bySpan = span / (long) itemHQ4;
        if (bySpan > AM_MAX_LAZY_ROWS) return AM_MAX_LAZY_ROWS;
        return (bySpan < 0L) ? 0 : (int) bySpan;
    }

    public static long lazyLogicalBaseQ4(long windowOriginYQ4, long windowSpanQ4,
                                         long contentHQ4, long displayScaleQ4) {
        long sPhys = lazyPhysSurfaceQ4(displayScaleQ4);
        if (contentHQ4 <= sPhys) {
            return 0L;
        }
        long maxBase = contentHQ4 - sPhys;
        long ideal = windowOriginYQ4 - (sPhys - windowSpanQ4) / 2L;
        return clampLong(ideal, 0L, maxBase);
    }

    public static boolean lazyIsViewportCovered(long y, long contentHQ4, long listFrameHQ4,
                                                long logicalBaseYQ4, long sPhys,
                                                long windowOriginYQ4, long windowSpanQ4) {
        long maxScroll = Math.max(0L, contentHQ4 - listFrameHQ4);
        if (y < 0L || y > maxScroll) {
            return false;
        }
        long needStart = clampLong(y, 0L, contentHQ4);
        long needEnd = clampLong(y + listFrameHQ4, 0L, contentHQ4);
        if (needStart >= needEnd) {
            return true;
        }
        boolean surfaceOk = (contentHQ4 <= sPhys)
            || (y >= logicalBaseYQ4 && y + listFrameHQ4 <= logicalBaseYQ4 + sPhys);
        boolean windowOk = (needStart >= windowOriginYQ4 && needEnd <= windowOriginYQ4 + windowSpanQ4);
        return surfaceOk && windowOk;
    }

    /* ===================================================================== */
    /* Unsigned-Safe Little-Endian Readers & Writers                         */
    /* ===================================================================== */

    public static int rdU8(byte[] b, int off) {
        return b[off] & 0xFF;
    }

    public static int rdU16(byte[] b, int off) {
        return (b[off] & 0xFF) | ((b[off + 1] & 0xFF) << 8);
    }

    public static int rdI32(byte[] b, int off) {
        return (b[off] & 0xFF)
            | ((b[off + 1] & 0xFF) << 8)
            | ((b[off + 2] & 0xFF) << 16)
            | ((b[off + 3] & 0xFF) << 24);
    }

    public static long rdU32(byte[] b, int off) {
        return rdI32(b, off) & 0xFFFFFFFFL;
    }

    public static long rdI64(byte[] b, int off) {
        long lo = rdU32(b, off);
        long hi = rdU32(b, off + 4);
        return lo | (hi << 32);
    }

    public static void wrU16(byte[] b, int off, int v) {
        b[off]     = (byte) (v & 0xFF);
        b[off + 1] = (byte) ((v >>> 8) & 0xFF);
    }

    public static void wrU32(byte[] b, int off, long v) {
        b[off]     = (byte) (v & 0xFF);
        b[off + 1] = (byte) ((v >>> 8) & 0xFF);
        b[off + 2] = (byte) ((v >>> 16) & 0xFF);
        b[off + 3] = (byte) ((v >>> 24) & 0xFF);
    }

    public static void wrI32(byte[] b, int off, int v) {
        wrU32(b, off, v & 0xFFFFFFFFL);
    }

    public static void wrI64(byte[] b, int off, long v) {
        wrU32(b, off, v & 0xFFFFFFFFL);
        wrU32(b, off + 4, (v >>> 32) & 0xFFFFFFFFL);
    }

    /** Strictly decode UTF-8 bytes, throwing IllegalArgumentException on malformed UTF-8. */
    public static String decodeUtf8Strict(byte[] b, int off, int len) {
        if (len == 0) {
            return "";
        }
        CharsetDecoder dec = StandardCharsets.UTF_8.newDecoder()
            .onMalformedInput(CodingErrorAction.REPORT)
            .onUnmappableCharacter(CodingErrorAction.REPORT);
        try {
            return dec.decode(ByteBuffer.wrap(b, off, len)).toString();
        } catch (CharacterCodingException e) {
            throw new IllegalArgumentException("Invalid UTF-8 sequence in wire payload", e);
        }
    }

    public static byte[] encodeUtf8(String s) {
        return (s == null || s.isEmpty()) ? new byte[0] : s.getBytes(StandardCharsets.UTF_8);
    }

    /* ===================================================================== */
    /* AMEV v1 Encoders                                                      */
    /* ===================================================================== */

    /** Encode an empty 0-record AMEV v1 packet (e.g. AM_EV_FLAG_REQUEST_RESET). */
    public static byte[] encodeEmptyAmev(long viewEpoch, long lastFrameSeq, int flags) {
        byte[] buf = new byte[AM_AMEV_HDR_SIZE];
        wrU32(buf, 0, AM_MAGIC_AMEV & 0xFFFFFFFFL);
        wrU16(buf, 4, AM_PROTO_VERSION);
        wrU16(buf, 6, flags);
        wrU32(buf, 8, viewEpoch);
        wrU32(buf, 12, lastFrameSeq);
        wrU32(buf, 16, 0L);
        return buf;
    }

    /** Encode a 1-record AMEV v1 packet with optional UTF-8 string payload. */
    public static byte[] encodeSingleEvent(long viewEpoch, long lastFrameSeq, int flags,
                                           int kind, long targetNodeId, long handlerId,
                                           long timestampMs, long arg0,
                                           int arg1, int arg2, int arg3, int arg4,
                                           long auxSeq, String optUtf8Text) {
        byte[] strBytes = encodeUtf8(optUtf8Text);
        if (strBytes.length > AM_STR_MAX_BYTES) {
            throw new IllegalArgumentException("AMEV string payload exceeds 65535 bytes");
        }
        byte[] buf = new byte[AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE + strBytes.length];
        wrU32(buf, 0, AM_MAGIC_AMEV & 0xFFFFFFFFL);
        wrU16(buf, 4, AM_PROTO_VERSION);
        wrU16(buf, 6, flags);
        wrU32(buf, 8, viewEpoch);
        wrU32(buf, 12, lastFrameSeq);
        wrU32(buf, 16, 1L);

        int r = AM_AMEV_HDR_SIZE;
        buf[r]     = (byte) (kind & 0xFF);
        buf[r + 1] = 0;
        wrU16(buf, r + 2, strBytes.length);
        wrU32(buf, r + 4, targetNodeId);
        wrU32(buf, r + 8, handlerId);
        wrU32(buf, r + 12, timestampMs);
        wrI64(buf, r + 16, arg0);
        wrI32(buf, r + 24, arg1);
        wrI32(buf, r + 28, arg2);
        wrI32(buf, r + 32, arg3);
        wrI32(buf, r + 36, arg4);
        wrU32(buf, r + 40, auxSeq);
        if (strBytes.length > 0) {
            System.arraycopy(strBytes, 0, buf, r + AM_AMEV_REC_HDR_SIZE, strBytes.length);
        }
        return buf;
    }

    /* ===================================================================== */
    /* AMEF v1 Decoder                                                       */
    /* ===================================================================== */

    public static final class AmEffectRecord {
        public final long effectId;
        public final int kind;
        public final byte[] payload;
        public final String payloadUtf8;

        public AmEffectRecord(long effectId, int kind, byte[] payload, String payloadUtf8) {
            this.effectId = effectId;
            this.kind = kind;
            this.payload = payload;
            this.payloadUtf8 = payloadUtf8;
        }
    }

    public static final class AmEffectPacket {
        public final long codeEpoch;
        public final List<AmEffectRecord> effects;

        public AmEffectPacket(long codeEpoch, List<AmEffectRecord> effects) {
            this.codeEpoch = codeEpoch;
            this.effects = Collections.unmodifiableList(effects);
        }
    }

    /** Strictly decode an AMEF v1 effect packet. Returns empty packet for empty/null input. */
    public static AmEffectPacket decodeAmef(byte[] bytes) {
        if (bytes == null || bytes.length == 0) {
            return new AmEffectPacket(0L, Collections.<AmEffectRecord>emptyList());
        }
        if (bytes.length < AM_AMEF_HDR_SIZE || bytes.length > AM_EFFECT_BUF_BYTES) {
            throw new IllegalArgumentException("Invalid AMEF length: " + bytes.length);
        }
        int magic = rdI32(bytes, 0);
        if (magic != AM_MAGIC_AMEF) {
            throw new IllegalArgumentException("Bad AMEF magic: 0x" + Integer.toHexString(magic));
        }
        int version = rdU16(bytes, 4);
        int flags = rdU16(bytes, 6);
        if (version != AM_PROTO_VERSION || flags != 0) {
            throw new IllegalArgumentException("Invalid AMEF version/flags");
        }
        long codeEpoch = rdU32(bytes, 8);
        long countLong = rdU32(bytes, 12);
        if (countLong > AM_MAX_EFFECTS_LIVE) {
            throw new IllegalArgumentException("AMEF effect count exceeds cap: " + countLong);
        }
        int count = (int) countLong;
        List<AmEffectRecord> list = new ArrayList<AmEffectRecord>(count);
        int pos = AM_AMEF_HDR_SIZE;
        for (int i = 0; i < count; i++) {
            if (pos > bytes.length - 8) {
                throw new IllegalArgumentException("Truncated AMEF record");
            }
            long effId = rdU32(bytes, pos);
            int kind = rdU8(bytes, pos + 4);
            int reserved = rdU8(bytes, pos + 5);
            int payloadLen = rdU16(bytes, pos + 6);
            pos += 8;
            if (reserved != 0 || pos > bytes.length - payloadLen) {
                throw new IllegalArgumentException("Malformed AMEF record header/payload");
            }
            byte[] payload = new byte[payloadLen];
            System.arraycopy(bytes, pos, payload, 0, payloadLen);
            String utf8 = decodeUtf8Strict(bytes, pos, payloadLen);
            pos += payloadLen;
            list.add(new AmEffectRecord(effId, kind, payload, utf8));
        }
        if (pos != bytes.length) {
            throw new IllegalArgumentException("Trailing bytes in AMEF packet");
        }
        return new AmEffectPacket(codeEpoch, list);
    }
}

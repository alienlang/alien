/* Optional C11 companion to lib/touch/primitives.aln. No runtime/allocator dependency. */
#ifndef AM_PRIMITIVES_H
#define AM_PRIMITIVES_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct { int64_t first, end; } AmPrimRange;
typedef struct { int64_t row, column, x, y, w, h; } AmPrimRect;
typedef struct { int64_t count, columns, w, h, x_gap, y_gap; } AmPrimGrid;

AmPrimGrid am_prim_grid(int64_t count, int64_t columns, int64_t w, int64_t h,
                        int64_t x_gap, int64_t y_gap);
int64_t am_prim_grid_height(AmPrimGrid grid);
bool am_prim_grid_item(AmPrimGrid grid, int64_t index, AmPrimRect *out);
AmPrimRange am_prim_grid_window(AmPrimGrid grid, int64_t y, int64_t h, int64_t pad);

typedef struct { int64_t column, row, top, bottom, peak; } AmPrimTile;
typedef struct { int64_t top, column, row; } AmPrimColumn;
typedef struct {
    int64_t count, columns, w, x_gap, height;
    AmPrimTile *tiles;
    int64_t *starts, *indices;
} AmPrimMasonry;

/* After clamping count to [0, 2^24] and columns to [1, max(1,count)], provide
 * count tiles and indices, columns+1 starts, and columns scratch heap entries.
 * Buffers must not overlap. Scratch can be reused after construction. */
void am_prim_masonry(AmPrimMasonry *out, const int64_t *heights, int64_t count,
                     int64_t columns, int64_t w, int64_t x_gap, int64_t y_gap,
                     AmPrimTile *tiles, int64_t *starts, int64_t *indices, AmPrimColumn *heap);
bool am_prim_masonry_item(const AmPrimMasonry *m, int64_t index, AmPrimRect *out);
AmPrimRange am_prim_masonry_window(const AmPrimMasonry *m, int64_t y, int64_t h, int64_t pad);
AmPrimRange am_prim_masonry_column_window(const AmPrimMasonry *m, int64_t col,
                                           int64_t y, int64_t h, int64_t pad);
int64_t am_prim_masonry_column_index(const AmPrimMasonry *m, int64_t col, int64_t row);

typedef struct { int64_t id, top, height; } AmPrimSection;
typedef struct { int64_t id, y; } AmPrimPinned;
bool am_prim_sticky_header(const AmPrimSection *sections, size_t count, int64_t y, AmPrimPinned *out);

typedef enum {
    AM_PRIM_DRAG, AM_PRIM_RELEASE, AM_PRIM_CANCEL, AM_PRIM_FINISH, AM_PRIM_SETTLED,
    AM_PRIM_OPEN, AM_PRIM_INSETS, AM_PRIM_RESET
} AmPrimEvent;
/* A nonnegative immediate: low three bits are the phase, upper bits the Q4 offset. */
typedef int64_t AmPrimGesture;
int64_t am_prim_state_kind(AmPrimGesture state);
int64_t am_prim_state_offset(AmPrimGesture state);
AmPrimGesture am_prim_pull_step(AmPrimGesture state, AmPrimEvent event, int64_t drag);
int64_t am_prim_sheet_anchor(int64_t detent, int64_t viewport, int64_t keyboard, int64_t peek, int64_t top);
AmPrimGesture am_prim_sheet_step(AmPrimGesture state, AmPrimEvent event, int64_t y,
                                int64_t velocity, int64_t viewport, int64_t keyboard,
                                int64_t peek, int64_t top, bool dismiss);
AmPrimGesture am_prim_swipe_step(AmPrimGesture state, AmPrimEvent event, int64_t travel,
                                int64_t row_width, int64_t action_width);

typedef enum { AM_PRIM_CONTENT, AM_PRIM_SPACE, AM_PRIM_BREAK } AmPrimClusterKind;
typedef struct {
    int64_t start, end, width, height, ellipsis_width;
    AmPrimClusterKind kind;
    bool break_before;
} AmPrimCluster;
typedef struct { int64_t start, end, width, height; bool ellipsis; } AmPrimLine;
typedef struct { int64_t width, height; size_t line_count; bool truncated; } AmPrimMeasure;

/* Renderer-neutral metric interface: provide the text-clusters stream or
 * equivalent native metrics. UTF-8 shaping/segmentation and memo ownership
 * belong to the caller. Returns false on an invalid stream or short output. */
bool am_prim_measure_clusters(const AmPrimCluster *clusters, size_t count, int64_t width,
                              int64_t max_lines, AmPrimLine *lines, size_t cap, AmPrimMeasure *out);

typedef enum { AM_PRIM_GROUP, AM_PRIM_HEADING, AM_PRIM_CONTROL, AM_PRIM_DIALOG } AmPrimRole;
enum {
    AM_PRIM_INTERACTIVE = 1, AM_PRIM_FOCUSABLE = 2, AM_PRIM_HIDDEN = 4,
    AM_PRIM_DISABLED = 8, AM_PRIM_MODAL = 16, AM_PRIM_TRAP = 32
};
typedef struct AmPrimNode {
    int64_t id, heading_level, z, order, w, h;
    AmPrimRole role;
    unsigned flags;
    bool has_label; /* Valid nonblank accessible name, normalized by adapter. */
    const struct AmPrimNode *children;
    size_t child_count;
} AmPrimNode;
typedef enum {
    AM_PRIM_MISSING_LABEL, AM_PRIM_SMALL_TARGET, AM_PRIM_MISSING_ROLE, AM_PRIM_MODAL_NO_TRAP,
    AM_PRIM_HEADING_HIERARCHY, AM_PRIM_MISSING_HEADING
} AmPrimIssueCode;
typedef struct { int64_t id; AmPrimIssueCode code; } AmPrimIssue;

/* Work and merge scratch are separate buffers; each takes up to one pointer
 * per node. Trees deeper than 256, or results exceeding supplied capacities,
 * return false. Outputs are only valid on success. */
bool am_prim_focus_order(const AmPrimNode *root, const AmPrimNode **work, const AmPrimNode **scratch,
                         size_t work_cap, int64_t *ids, size_t cap, size_t *count);
bool am_prim_lint_a11y(const AmPrimNode *root, const AmPrimNode **work, const AmPrimNode **scratch,
                       size_t work_cap, AmPrimIssue *issues, size_t cap, size_t *count);
#endif

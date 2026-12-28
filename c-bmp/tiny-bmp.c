#ifndef UNICODE
#define UNICODE
#endif
#ifndef _UNICODE
#define _UNICODE
#endif
#include <windows.h>
#include <string.h>
#include <intrin.h>
#include "poems100_packed.h"

#ifndef NI
#define NI
#endif

/* Freestanding CRT shims via CPU string instructions (no msvcrt) */
#pragma function(memset, memcpy)
#pragma intrinsic(__stosb, __movsb)
void *__cdecl memset(void *dst, int c, size_t n) {
    __stosb((unsigned char *)dst, (unsigned char)c, n);
    return dst;
}
void *__cdecl memcpy(void *dst, const void *src, size_t n) {
    __movsb((unsigned char *)dst, (const unsigned char *)src, n);
    return dst;
}

#define W 1920
#define H 1080
#define STRIDE (W * 3)
#define CLAMPB(v) ((v) < 0 ? 0 : ((v) > 255 ? 255 : (v)))

static NI int wlen(const wchar_t *s) { int n = 0; while (s[n]) n++; return n; }
static NI void wcopy(wchar_t *d, int cap, const wchar_t *s) {
    int i = 0; while (s[i] && i < cap - 1) { d[i] = s[i]; i++; } d[i] = 0;
}
static void wcat(wchar_t *d, int cap, const wchar_t *s) {
    int n = wlen(d); wcopy(d + n, cap - n, s);
}
static int weq(const wchar_t *a, const wchar_t *b) {
    while (*a && *a == *b) { a++; b++; } return *a == *b;
}
static NI int weqi(const wchar_t *a, const wchar_t *b) {
    while (*a) {
        wchar_t x = *a++, y = *b++;
        if (x >= L'a' && x <= L'z') x -= 32;
        if (y >= L'a' && y <= L'z') y -= 32;
        if (x != y) return 0;
    }
    return *b == 0;
}
static NI int starts_iw(const wchar_t *s, const wchar_t *pre) {
    for (int i = 0; pre[i]; i++) {
        wchar_t a = s[i], b = pre[i];
        if (a >= L'a' && a <= L'z') a -= 32;
        if (b >= L'a' && b <= L'z') b -= 32;
        if (a != b) return 0;
    }
    return 1;
}

/* Console output without stdio */
static NI void write_u8(const char *s, int n) {
    DWORD wr; HANDLE h = GetStdHandle(STD_OUTPUT_HANDLE);
    if (h) WriteFile(h, s, (DWORD)n, &wr, NULL);
}
static NI void write_w(const wchar_t *ws) {
    char b[512];
    int n = WideCharToMultiByte(CP_UTF8, 0, ws, -1, b, (int)sizeof(b) - 1, NULL, NULL);
    if (n > 0) write_u8(b, n - 1);
}
static NI void write_u64(unsigned long long v) {
    char b[24]; int i = 24; b[--i] = 0;
    do { b[--i] = (char)('0' + (int)(v % 10ULL)); v /= 10ULL; } while (v);
    write_u8(b + i, 23 - i);
}
#define PUTL(s) write_u8((s), (int)(sizeof(s) - 1))

/* Deterministic integer value noise (Q8 coords, returns 0..255) */
static NI unsigned int hash32(unsigned int x) {
    x ^= x >> 16; x *= 0x7feb352du;
    x ^= x >> 15; x *= 0x846ca68bu;
    x ^= x >> 16;
    return x;
}
static NI int noise8(int qx, int qy, unsigned int s) {
    int xi = qx >> 8, yi = qy >> 8;
    int fx = qx & 255, fy = qy & 255;
    int u0 = (fx * fx * (768 - 2 * fx)) >> 16, v0 = (fy * fy * (768 - 2 * fy)) >> 16;
    int u = u0 + (u0 >> 7), v = v0 + (v0 >> 7); /* exact 0..256 endpoints: seamless grid */
    unsigned int ux = (unsigned int)xi * 374761393u, uy = (unsigned int)yi * 668265263u ^ s;
    int a = (int)(hash32(ux ^ uy) & 255u);
    int b = (int)(hash32((ux + 374761393u) ^ uy) & 255u);
    int c = (int)(hash32(ux ^ (uy + 668265263u)) & 255u);
    int d = (int)(hash32((ux + 374761393u) ^ (uy + 668265263u)) & 255u);
    int ab = a + (((b - a) * u) >> 8);
    int cd = c + (((d - c) * u) >> 8);
    return ab + (((cd - ab) * v) >> 8);
}

typedef struct {
    int base_y, amp, K, xpeak, alpha, fade_h;
    int ir, ig, ib, seed_off;
} Mtn;

static const Mtn MTNS[5] = {
    { 760, 680, 180000, 740, 26, 195, 120, 126, 134,  17 },
    { 830, 660, 155000, 560, 35, 210, 102, 108, 116,  53 },
    { 900, 640, 135000, 860, 46, 225,  84,  90,  98,  97 },
    { 975, 600, 115000, 500, 58, 240,  64,  70,  77, 131 },
    {1055, 520,  95000, 720, 72, 255,  48,  53,  60, 179 }
};

static NI void draw_bird(BYTE *bits, int cx, int cy, int hw, int lift, int alpha) {
    int x0 = cx - hw - 2, x1 = cx + hw + 2;
    int y0 = cy - lift - 3, y1 = cy + 4;
    for (int y = y0; y <= y1; y++) {
        for (int x = x0; x <= x1; x++) {
            int dx = x - cx, ax = dx < 0 ? -dx : dx;
            if (ax > hw + 1) continue;
            int ycq = cy * 16 - ((lift * 16 * dx * dx) / (hw * hw));
            int dyq = y * 16 - ycq; if (dyq < 0) dyq = -dyq;
            int ht = 18 - (ax * 10) / (hw + 1);
            int cov = ht + 8 - dyq; if (cov < 0) continue; if (cov > 16) cov = 16;
            int a = (alpha * cov) >> 4;
            BYTE *p = bits + (size_t)(H - 1 - y) * STRIDE + (size_t)x * 3;
            p[0] = (BYTE)(p[0] + (((54 - p[0]) * a) >> 8));
            p[1] = (BYTE)(p[1] + (((58 - p[1]) * a) >> 8));
            p[2] = (BYTE)(p[2] + (((62 - p[2]) * a) >> 8));
        }
    }
}

static NI void draw_layer(short *raw, short *ridge, BYTE *bits, const Mtn *m, unsigned int sbase, int layer_idx) {
    unsigned int sd = (unsigned int)m->seed_off + sbase;
    for (int x = 0; x < W; x++) {
        int n1 = noise8(x, 17, sd);
        int n2 = noise8(x + (x >> 1), 53, sd + 7u);
        int n3 = noise8((x * 5) >> 1, 91, sd + 23u);
        int peaks = (n1 * 5 + n2 * 2 + n3) >> 3; /* 0..255 rounded multi-scale hills */
        int t = x - m->xpeak;
        int env = 148 + (108 * m->K) / (m->K + t * t); /* gentle envelope, not single dome */
        int rt = 256;
        if (x > 1060) rt = 256 - ((x - 1060) * 150) / 860; /* keep soft hills right */
        int pe = (peaks * env * rt) >> 16;
        int bvar = ((noise8(x >> 1, 29, sd + 501u) - 128) * 3) / 4;
        bvar = (bvar * rt) >> 8;
        raw[x] = (m->base_y + bvar - (m->amp * pe >> 8)) * 16;
    }
    /* Binomial smoothing ([1,4,6,4,1]/16) for brush-smooth crests */
    for (int x = 0; x < W; x++) {
        int x1 = x > 0 ? x - 1 : 0, x2 = x > 1 ? x - 2 : 0;
        int y1 = x < W - 1 ? x + 1 : W - 1, y2 = x < W - 2 ? x + 2 : W - 1;
        ridge[x] = (short)((raw[x2] + 4 * raw[x1] + 6 * raw[x] + 4 * raw[y1] + raw[y2]) >> 4);
    }
    for (int x = 0; x < W; x++) {
        int rq = ridge[x];
        int fl = m->fade_h + (((noise8(x, 3, sd + 77u) - 128) * m->fade_h) >> 8);
        int y0 = (rq >> 4) - 2; if (y0 < 0) y0 = 0;
        int y1 = (rq >> 4) + fl; if (y1 >= H) y1 = H - 1;
        unsigned int ts = sd * 3u + 41u;
        for (int y = y0; y <= y1; y++) {
            int dq4 = (y << 4) - rq;
            int cov = dq4 + 8; if (cov < 0) cov = 0; if (cov > 16) cov = 16;
            int edge = cov << 4;
            int u = dq4 > 0 ? (dq4 >> 4) : 0;
            int w = 256 - (u * 256) / fl; if (w < 0) w = 0;
            w = (w * w) >> 8;
            int blot = noise8(x * 2, y * 3, ts);
            int streak = noise8(x * 12, y >> 2, ts + 19u);
            int tex = 152 + (blot >> 2) + (streak >> 3);
            int a = ((((m->alpha * edge) >> 8) * w >> 8) * tex) >> 8;
            if (dq4 < 96 && dq4 > -16) {
                int ca = (((m->alpha * (96 - dq4)) >> 7) * edge) >> 8;
                a += ca;
            }
            int cap = m->alpha + (m->alpha >> 2);
            if (a > cap) a = cap;
            BYTE *p = bits + (size_t)(H - 1 - y) * STRIDE + (size_t)x * 3;
            p[0] = (BYTE)(p[0] + (((m->ib - p[0]) * a) >> 8));
            p[1] = (BYTE)(p[1] + (((m->ig - p[1]) * a) >> 8));
            p[2] = (BYTE)(p[2] + (((m->ir - p[2]) * a) >> 8));
        }
    }
    /* Mist ribbon drifting in front of far/mid ranges */
    if (layer_idx == 1 || layer_idx == 3) {
        unsigned int ms = sd + 911u;
        int base_m = m->base_y + 85;
        for (int x = 0; x < W; x++) {
            int my = base_m + ((noise8(x, 7, ms) - 128) >> 1);
            int ya = my - 64, yb = my + 64; if (ya < 0) ya = 0; if (yb >= H) yb = H - 1;
            for (int y = ya; y <= yb; y++) {
                int d = y - my; if (d < 0) d = -d;
                int f = 64 - d;
                int ma = (f * f * 66) >> 12;
                BYTE *p = bits + (size_t)(H - 1 - y) * STRIDE + (size_t)x * 3;
                p[0] = (BYTE)(p[0] + ((226 - p[0]) * ma >> 8));
                p[1] = (BYTE)(p[1] + ((236 - p[1]) * ma >> 8));
                p[2] = (BYTE)(p[2] + ((242 - p[2]) * ma >> 8));
            }
        }
    }
}

static NI void render_paper(BYTE *bits, unsigned int seed) {
    unsigned int s1 = hash32(seed ^ 0x101u), s2 = hash32(seed ^ 0x202u);
    unsigned int s4 = hash32(seed ^ 0x404u);
    BYTE *dst = bits; /* bottom-up DIB: memory row 0 = logical y = H-1 */
    for (int y = H - 1; y >= 0; y--) {
        int dy = y - 520;
        int vy = (dy * dy) >> 16;
        for (int x = 0; x < W; x++) {
            int m1 = noise8(x + (x >> 1), y + (y >> 1), s1);
            int m2 = noise8(x * 3, y * 3, s2);
            unsigned int gh = hash32((unsigned int)(x + y * W) ^ s4);
            int dx = x - 860;
            int vig = vy + ((dx * dx) >> 17);
            int d = (((m1 - 128) * 6 + (m2 - 128) * 3) + (int)(gh & 255u) - 128) >> 7; /* 1-LSB dither */
            unsigned int fl = gh >> 8;
            if ((fl & 63u) == 0) d -= 6; else if ((fl & 63u) == 1) d += 6; /* mulberry flecks */
            int r = CLAMPB(241 + d - vig);
            int g = CLAMPB(235 + d - vig - (vig >> 1));
            int b = CLAMPB(222 + d - vig - vig);
            dst[0] = (BYTE)b; dst[1] = (BYTE)g; dst[2] = (BYTE)r;
            dst += 3;
        }
    }
}

static void render_scene(short *raw, short *ridge, BYTE *bits, unsigned int seed) {
    render_paper(bits, seed);
    unsigned int sbase = seed & 0x3fffu;
    for (int L = 0; L < 5; L++) draw_layer(raw, ridge, bits, &MTNS[L], sbase, L);
    int bs = (int)(seed % 23u) - 11;
    draw_bird(bits, 392 + bs, 288, 12, 6, 112);
    draw_bird(bits, 434 + bs, 266, 10, 5, 104);
    draw_bird(bits, 472 + bs, 294, 11, 5,  96);
    draw_bird(bits, 342 + bs, 314,  9, 4,  88);
    draw_bird(bits, 512 + bs, 278,  8, 4,  80);
}

/* GDI KaiTi vertical typesetting */
static int is_kaiti(const wchar_t *s) {
    return weq(s, L"\u6977\u4f53") || weq(s, L"KaiTi") ||
           weq(s, L"\u534e\u6587\u6977\u4f53") || weq(s, L"STKaiti");
}
static NI HFONT mkfont(int px, int wt, const wchar_t *face) {
    return CreateFontW(-px, 0, 0, 0, wt, 0, 0, 0, GB2312_CHARSET, OUT_DEFAULT_PRECIS,
        CLIP_DEFAULT_PRECIS, ANTIALIASED_QUALITY, DEFAULT_PITCH | FF_DONTCARE, face);
}
static NI void vcol(HDC hdc, HFONT hf, int px, int xc, int yt, int pitch, const wchar_t *s) {
    HGDIOBJ old = SelectObject(hdc, hf);
    for (int i = 0; s[i]; i++) TextOutW(hdc, xc - px / 2, yt + i * pitch, s + i, 1);
    SelectObject(hdc, old);
}

/* Pixel-space vermilion seal (solid baiwen seal ground, no brush/pen imports) */
static void seal_box(BYTE *bits, int sx, int sy, int sw, int sh) {
    for (int y = sy; y < sy + sh; y++) {
        BYTE *row = bits + (size_t)(H - 1 - y) * STRIDE + (size_t)sx * 3;
        for (int x = 0; x < sw; x++) {
            int edge = (x == 0 || x == sw - 1 || y == sy || y == sy + sh - 1);
            row[x * 3 + 0] = (BYTE)(edge ? 34 : 40);
            row[x * 3 + 1] = (BYTE)(edge ? 44 : 52);
            row[x * 3 + 2] = (BYTE)(edge ? 160 : 178);
        }
    }
}

static void draw_text(HDC hdc, BYTE *bits, int poem_idx, wchar_t *face_out, int face_cap) {
    const PackedPoem *p = &POEM_INDEX[poem_idx];
    const wchar_t *cands[4] = { L"\u6977\u4f53", L"KaiTi", L"\u534e\u6587\u6977\u4f53", L"SimSun" };
    wcopy(face_out, face_cap, cands[3]);
    for (int i = 0; i < 4; i++) {
        HFONT hf = mkfont(40, FW_NORMAL, cands[i]); if (!hf) continue;
        HGDIOBJ old = SelectObject(hdc, hf); wchar_t f[64]; f[0] = 0;
        GetTextFaceW(hdc, 64, f);
        SelectObject(hdc, old);
        if (is_kaiti(f)) { wcopy(face_out, face_cap, f); break; }
    }
    SetBkMode(hdc, TRANSPARENT);
    HFONT ft = mkfont(46, FW_MEDIUM, face_out);
    HFONT fb = mkfont(43, FW_NORMAL, face_out);
    HFONT fa = mkfont(29, FW_NORMAL, face_out);
    HFONT fs = mkfont(20, FW_NORMAL, face_out);

    const wchar_t *title = POEM_TEXT + p->title;
    const wchar_t *author = POEM_TEXT + p->author;
    const int xt = 1732, xb0 = xt - 94;
    SetTextColor(hdc, RGB(29, 28, 27));
    vcol(hdc, ft, 46, xt, 152, 62, title);

    SetTextColor(hdc, RGB(35, 33, 31));
    int n = p->n; if (n > 6) n = 6;
    int last_x = xb0;
    for (int i = 0; i < n; i++) {
        last_x = xb0 - i * 76;
        vcol(hdc, fb, 43, last_x, 222, 64, POEM_TEXT + p->lines[i]);
    }

    int xa = last_x - 74, ya = 300;
    int alen = wlen(author);
    SetTextColor(hdc, RGB(80, 75, 69));
    vcol(hdc, fa, 29, xa, ya, 42, author);

    int sw = 32, sh = (alen - 1) * 22 + 36;
    int sx = xa - sw / 2, sy = ya + alen * 42 + 18;
    GdiFlush();
    seal_box(bits, sx, sy, sw, sh);

    SetTextColor(hdc, RGB(246, 239, 226));
    vcol(hdc, fs, 20, xa, sy + 8, 22, author);

    GdiFlush();
}

/* Ink granulation on glyph strokes & carved-stone wear on the vermilion seal */
static void finish_ink(BYTE *bits, int poem_idx, unsigned int seed) {
    const PackedPoem *p = &POEM_INDEX[poem_idx];
    int n = p->n; if (n > 6) n = 6;
    int last_x = (1732 - 94) - (n - 1) * 76;
    int xa = last_x - 74;
    int alen = wlen(POEM_TEXT + p->author);
    int sy = 300 + alen * 42 + 18, sh = (alen - 1) * 22 + 36;
    int by1 = sy + sh; if (by1 < 668) by1 = 668;
    unsigned int st = seed ^ 0xA5A5F00Du;
    for (int y = 140; y < by1; y++) {
        BYTE *row = bits + (size_t)(H - 1 - y) * STRIDE;
        for (int x = xa - 32; x < 1764; x++) {
            BYTE *px = row + x * 3;
            st = hash32(st + (unsigned int)x);
            int r = px[2], g = px[1];
            if (r - g > 55) {
                if ((st & 7u) == 0) {
                    px[0] = (BYTE)(px[0] + ((224 - px[0]) * 110 >> 8));
                    px[1] = (BYTE)(px[1] + ((237 - px[1]) * 110 >> 8));
                    px[2] = (BYTE)(px[2] + ((243 - px[2]) * 110 >> 8));
                }
            } else if (r < 170 && g < 170) {
                int dd = (int)(st & 7u) - 3; /* -3..+4 ink mottling */
                px[0] = (BYTE)CLAMPB(px[0] + dd);
                px[1] = (BYTE)CLAMPB(g + dd);
                px[2] = (BYTE)CLAMPB(r + dd);
            }
        }
    }
}

static void ensure_dirs(const wchar_t *path) {
    wchar_t tmp[1024]; wcopy(tmp, 1024, path);
    int len = wlen(tmp);
    int start = (len >= 2 && tmp[1] == L':') ? 3 : 0;
    for (int i = start; i < len; i++) {
        if (tmp[i] == L'\\' || tmp[i] == L'/') {
            wchar_t save = tmp[i]; tmp[i] = 0;
            CreateDirectoryW(tmp, NULL);
            tmp[i] = save;
        }
    }
}

static int save_bmp(const wchar_t *path, const BYTE *bits) {
    HANDLE hf = CreateFileW(path, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    if (hf == INVALID_HANDLE_VALUE) return 0;
    BYTE h[54];
    memset(h, 0, 54);
    unsigned int fsize = 54u + (unsigned int)(STRIDE * H);
    h[0] = 'B'; h[1] = 'M';
    h[2] = (BYTE)fsize; h[3] = (BYTE)(fsize >> 8); h[4] = (BYTE)(fsize >> 16); h[5] = (BYTE)(fsize >> 24);
    h[10] = 54; h[14] = 40;
    h[18] = 0x80; h[19] = 7;                 /* 1920 = 0x0780 */
    h[22] = 0x38; h[23] = 4;                 /* 1080 = 0x0438 */
    h[26] = 1; h[28] = 24;
    unsigned int isz = (unsigned int)(STRIDE * H);
    h[34] = (BYTE)isz; h[35] = (BYTE)(isz >> 8); h[36] = (BYTE)(isz >> 16); h[37] = (BYTE)(isz >> 24);
    h[38] = 0xC4; h[39] = 0x0E;              /* 3780 ppm (96 DPI) */
    h[42] = 0xC4; h[43] = 0x0E;
    DWORD wr = 0;
    int ok = WriteFile(hf, h, 54, &wr, NULL) && wr == 54 &&
             WriteFile(hf, bits, isz, &wr, NULL) && wr == isz;
    CloseHandle(hf);
    return ok;
}

static int apply_wallpaper(const wchar_t *fullpath) {
    HKEY hk = NULL; DWORD zero = 0;
    int ok_bg = 0;
    if (RegCreateKeyExW(HKEY_CURRENT_USER, L"Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\Wallpapers",
        0, NULL, REG_OPTION_NON_VOLATILE, KEY_SET_VALUE, NULL, &hk, NULL) == ERROR_SUCCESS) {
        if (RegSetValueExW(hk, L"BackgroundType", 0, REG_DWORD, (const BYTE *)&zero, 4) == ERROR_SUCCESS) ok_bg = 1;
        RegCloseKey(hk);
    }
    if (RegOpenKeyExW(HKEY_CURRENT_USER, L"Control Panel\\Desktop", 0, KEY_SET_VALUE, &hk) == ERROR_SUCCESS) {
        RegSetValueExW(hk, L"WallpaperStyle", 0, REG_SZ, (const BYTE *)L"10", 6);
        RegSetValueExW(hk, L"TileWallpaper", 0, REG_SZ, (const BYTE *)L"0", 4);
        RegCloseKey(hk);
    }
    return SystemParametersInfoW(SPI_SETDESKWALLPAPER, 0, (PVOID)fullpath, SPIF_UPDATEINIFILE | SPIF_SENDCHANGE) ? (ok_bg ? 1 : 2) : 0;
}

static NI int parse_i64(const wchar_t *s, long long *out) {
    int neg = 0; while (*s == L' ' || *s == L'\t') s++;
    if (*s == L'-') { neg = 1; s++; } else if (*s == L'+') s++;
    if (*s < L'0' || *s > L'9') return 0;
    unsigned long long v = 0;
    for (; *s >= L'0' && *s <= L'9'; s++) v = v * 10ULL + (unsigned long long)(*s - L'0');
    *out = neg ? -(long long)v : (long long)v;
    return 1;
}

static NI int next_tok(const wchar_t **pp, wchar_t *out, int cap) {
    const wchar_t *p = *pp;
    while (*p == L' ' || *p == L'\t' || *p == L'\r' || *p == L'\n') p++;
    if (!*p) { *pp = p; out[0] = 0; return 0; }
    int n = 0, inq = 0;
    while (*p) {
        wchar_t c = *p;
        if (c == L'"') { inq = !inq; p++; continue; }
        if (!inq && (c == L' ' || c == L'\t' || c == L'\r' || c == L'\n')) break;
        if (n < cap - 1) out[n++] = c;
        p++;
    }
    out[n] = 0; *pp = p;
    return 1;
}

static int app_main(unsigned char *arena) {
    wchar_t *out_buf = (wchar_t *)(arena + 0);
    wchar_t *seed_buf = (wchar_t *)(arena + 2048);
    wchar_t *tok = (wchar_t *)(arena + 2304);
    wchar_t *full = (wchar_t *)(arena + 4352);
    short *raw = (short *)(arena + 8192), *ridge = (short *)(arena + 12288);
    const wchar_t *out_arg = NULL;
    int no_apply = 0, has_seed = 0, bad = 0;
    long long seed_val = 0;
    const wchar_t *p = GetCommandLineW();
    next_tok(&p, tok, 1024);
    while (next_tok(&p, tok, 1024)) {
        if (weqi(tok, L"--no-apply")) no_apply = 1;
        else if (weqi(tok, L"--out")) {
            if (next_tok(&p, tok, 1024) && tok[0]) { wcopy(out_buf, 1024, tok); out_arg = out_buf; } else bad = 1;
        } else if (starts_iw(tok, L"--out=")) {
            wcopy(out_buf, 1024, tok + 6); if (out_buf[0]) out_arg = out_buf; else bad = 1;
        } else if (weqi(tok, L"--seed")) {
            if (next_tok(&p, seed_buf, 64) && parse_i64(seed_buf, &seed_val)) has_seed = 1; else bad = 1;
        } else if (starts_iw(tok, L"--seed=")) {
            wcopy(seed_buf, 64, tok + 7); if (parse_i64(seed_buf, &seed_val)) has_seed = 1; else bad = 1;
        } else bad = 1;
    }
    if (bad) { PUTL("Usage: tiny-bmp [--out <path>] [--no-apply] [--seed N]\r\n"); return 2; }

    unsigned int seed;
    int poem_idx;
    if (has_seed) {
        poem_idx = (int)(((seed_val % 100LL) + 100LL) % 100LL);
        seed = hash32((unsigned int)seed_val ^ 0x68BC21EBu);
    } else {
        SYSTEMTIME st; GetLocalTime(&st);
        unsigned int dk = (unsigned int)st.wYear * 10000u + (unsigned int)st.wMonth * 100u + (unsigned int)st.wDay;
        seed = hash32(dk ^ 0x5BD1E995u);
        poem_idx = (int)(seed % 100u);
    }

    if (out_arg) wcopy(full, 1024, out_arg);
    else {
        full[0] = 0;
        GetEnvironmentVariableW(L"LOCALAPPDATA", full, 900);
        if (full[0]) wcat(full, 1024, L"\\PoetryMini\\wallpaper.bmp");
        else wcopy(full, 1024, L"wallpaper.bmp");
    }
    ensure_dirs(full);

    HDC hdc = CreateCompatibleDC(NULL); if (!hdc) return 10;
    BITMAPINFO bmi; memset(&bmi, 0, sizeof(bmi));
    bmi.bmiHeader.biSize = sizeof(BITMAPINFOHEADER);
    bmi.bmiHeader.biWidth = W; bmi.bmiHeader.biHeight = H; /* bottom-up */
    bmi.bmiHeader.biPlanes = 1; bmi.bmiHeader.biBitCount = 24;
    bmi.bmiHeader.biCompression = BI_RGB;
    void *bits = NULL;
    HBITMAP hbm = CreateDIBSection(hdc, &bmi, DIB_RGB_COLORS, &bits, NULL, 0);
    if (!hbm || !bits) { DeleteDC(hdc); return 11; }
    SelectObject(hdc, hbm);

    render_scene(raw, ridge, (BYTE *)bits, seed);
    wchar_t face[64];
    draw_text(hdc, (BYTE *)bits, poem_idx, face, 64);
    finish_ink((BYTE *)bits, poem_idx, seed);

    int ok = save_bmp(full, (const BYTE *)bits);
    if (!ok) { PUTL("BMP write failed\r\n"); return 20; }

    int did_apply = (!out_arg && !no_apply);
    int ap = did_apply ? apply_wallpaper(full) : 0;

    PUTL("OK index="); write_u64((unsigned long long)poem_idx);
    PUTL(" title="); write_w(POEM_TEXT + POEM_INDEX[poem_idx].title);
    PUTL(" author="); write_w(POEM_TEXT + POEM_INDEX[poem_idx].author);
    PUTL(" lines="); write_u64(POEM_INDEX[poem_idx].n);
    PUTL(" font="); write_w(face);
    PUTL(" bytes="); write_u64(54ULL + (unsigned long long)(STRIDE * H));
    PUTL(" applied="); write_u64((unsigned long long)ap);
    PUTL(" path="); write_w(full);
    PUTL("\r\n");
    if (did_apply && ap != 1) return 30;
    return 0;
}

void start(void) {
    SetErrorMode(SEM_NOGPFAULTERRORBOX | SEM_FAILCRITICALERRORS);
    unsigned char *arena = (unsigned char *)VirtualAlloc(NULL, 32768, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE);
    if (!arena) ExitProcess(12);
    ExitProcess((UINT)app_main(arena));
}
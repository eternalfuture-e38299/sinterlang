/* Minimal Sinter-subset -> JavaScript translator compiled to WebAssembly.
 * No libc: runs as wasm32-freestanding and exports one function.
 * Used by the website playground when wasm is available; the JS translator is
 * the fallback. Kept intentionally small and dependency-free. */

static int slen(const char *s) { int n = 0; while (s[n]) n++; return n; }
static int starts(const char *s, const char *p) { while (*p) { if (*s++ != *p++) return 0; } return 1; }
static void emit(const char *s, char *out, int *pos, int cap) {
    while (*s && *pos < cap - 1) { out[(*pos)++] = *s++; }
}
static void ch(char c, char *out, int *pos, int cap) { if (*pos < cap - 1) out[(*pos)++] = c; }
static char *trim(char *s) { while (*s == ' ' || *s == '\t' || *s == '\r') s++; return s; }

/* Copy src[start..end) into dst, NUL terminate. */
static void slice(const char *src, int start, int end, char *dst) {
    int i = 0;
    while (start + i < end) { dst[i] = src[start + i]; i++; }
    dst[i] = 0;
}

/* Find a substring in a NUL-terminated buffer; -1 when absent. */
static int find(const char *s, const char *needle) {
    int n = slen(needle);
    if (!n) return 0;
    for (int i = 0; s[i]; i++) {
        int ok = 1;
        for (int j = 0; j < n; j++) if (s[i + j] != needle[j]) { ok = 0; break; }
        if (ok) return i;
    }
    return -1;
}

int sinter_compile(const char *src, int len, char *out, int cap) {
    int pos = 0;
    int i = 0;
    char line[1024];
    while (i < len) {
        int end = i;
        while (end < len && src[end] != '\n') end++;
        int n = end - i;
        if (n > (int)sizeof(line) - 1) n = sizeof(line) - 1;
        slice(src, i, i + n, line);
        i = end + 1;

        char *p = trim(line);
        if (!*p || starts(p, "//") || starts(p, "module ") || starts(p, "import ")) continue;
        if (*p == '}' || *p == '{' || starts(p, "else")) { emit(p, out, &pos, cap); ch('\n', out, &pos, cap); continue; }

        /* for (i in a..b) { -> counted loop */
        if (starts(p, "for (")) {
            int in = find(p, " in "), dots = find(p, "..");
            if (in > 0 && dots > in) {
                char v[128], a[128], b[128];
                slice(p, 5, in, v);
                slice(p, in + 4, dots, a);
                int close = find(p, ")");
                if (close < 0) close = slen(p);
                slice(p, dots + 2, close, b);
                emit("for (let ", out, &pos, cap); emit(v, out, &pos, cap);
                emit(" = ", out, &pos, cap); emit(a, out, &pos, cap);
                emit("; ", out, &pos, cap); emit(v, out, &pos, cap);
                emit(" <= ", out, &pos, cap); emit(b, out, &pos, cap);
                emit("; ", out, &pos, cap); emit(v, out, &pos, cap);
                emit("++) {", out, &pos, cap); ch('\n', out, &pos, cap);
                continue;
            }
        }

        /* fun name(a: T, b: U): R { -> function name(a, b) { */
        if (starts(p, "fun ")) {
            int op = find(p, "("), cl = find(p, ")");
            if (op > 0 && cl > op) {
                emit("function ", out, &pos, cap);
                slice(p, 4, op, line); emit(trim(line), out, &pos, cap);
                ch('(', out, &pos, cap);
                int q = op + 1;
                while (q < cl) {
                    int comma = q;
                    while (comma < cl && p[comma] != ',') comma++;
                    char param[256]; slice(p, q, comma, param);
                    int colon = find(param, ":");
                    if (colon > 0) param[colon] = 0;
                    emit(trim(param), out, &pos, cap);
                    q = comma + 1;
                    if (q < cl) { ch(',', out, &pos, cap); ch(' ', out, &pos, cap); }
                }
                emit(") {", out, &pos, cap); ch('\n', out, &pos, cap);
                continue;
            }
        }

        /* val/var name: T = expr -> let name = expr; */
        if (starts(p, "val ") || starts(p, "var ")) {
            int eq = find(p, "=");
            if (eq > 0) {
                char head[128]; slice(p, 4, eq, head);
                int colon = find(head, ":");
                if (colon > 0) head[colon] = 0;
                emit("let ", out, &pos, cap); emit(trim(head), out, &pos, cap);
                emit(" = ", out, &pos, cap); emit(trim(p + eq + 1), out, &pos, cap);
                emit(";", out, &pos, cap); ch('\n', out, &pos, cap);
                continue;
            }
        }

        if (starts(p, "ret ")) { emit("return ", out, &pos, cap); emit(p + 4, out, &pos, cap); }
        else if (starts(p, "if (") || starts(p, "while (") || starts(p, "println(")) emit(p, out, &pos, cap);
        else { emit(p, out, &pos, cap); ch(';', out, &pos, cap); }
        ch('\n', out, &pos, cap);
    }
    out[pos] = 0;
    return pos;
}

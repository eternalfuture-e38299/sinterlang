#!/bin/sh
# tests/check.sh —— 回归验收脚本
#
#   sh tests/check.sh [sinter] [sinter]
#
# 判定方式由目录里的文件决定，脚本里没有用例清单：
#   examples/hello        正向：语言基础面（类、RAII、字符串、管道、when…）
#   examples/collections  综合：泛型容器 + 多模块 + 标准库
#   examples/broken       反向：必须编译失败，且诊断命中 expect_error.txt
#   tests/cases/*         专题回归（A.1 的临时字符串实参在这里）
#
#   expect.txt        构建成功后 `sinter build --run` 的输出要与它逐行一致
#   expect_error.txt  必须构建失败，且每一行都要出现在诊断里
#   assert_gen.txt    生成 C 的结构断言，每行 `<运算符>|<子串>`，
#                     运算符为 <=N / >=N / ==N；`#` 开头的行是注释。
#                     计数对象是该工程 build 目录下 gen/ 里的全部 .c。
#
# 注意：/sdcard、/storage 是 noexec 挂载点，二进制要先复制到 /tmp 再执行。
set -u

# Worker invocations receive the compiler through the environment; the first
# positional argument is the `--worker` mode flag, not a compiler path.
if [ "${1:-}" = "--worker" ] || [ "${1:-}" = "--worker-batch" ]; then
    SINTER=${SINTER:?worker requires SINTER}
else
    SINTER=${1:-${SINTER:-/tmp/cbin/sinter}}
fi
# 相对的编译器路径可能在子目录里执行时失效；先转绝对路径。
case "$SINTER" in /*) ;; *) SINTER="$PWD/$SINTER" ;; esac
# SINTER_ABS_NORMALIZED
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SINTER_VERSION=$(cat "$ROOT/VERSION")
export SINTER_VERSION
# Hashing the compiler once per run avoids 214 redundant sha256 passes.
COMPILER_HASH=$(sha256sum "$SINTER" 2>/dev/null | cut -d' ' -f1 || true)
[ -n "$COMPILER_HASH" ] || COMPILER_HASH=$SINTER
export COMPILER_HASH
WORK=${SINTER_TEST_WORK:-${TMPDIR:-/tmp}/sinter_projects_$$}
# Cases are independent; run them in parallel by default.  Stage/fixpoint
# tests live in check_sinter.sh and stay strictly serial.
JOBS=${SINTER_TEST_JOBS:-$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)}
CACHE=${SINTER_TEST_CACHE:-/tmp/sinter_test_cache}
RESULTS="$WORK/results"

for bin in "$SINTER"; do
    if [ -f "$bin" ] && [ ! -x "$bin" ]; then
        cp "$bin" "$WORK.$(basename "$bin")" && chmod 755 "$WORK.$(basename "$bin")"
    fi
done
[ -x "$SINTER" ] || { echo "错误: sinter 不可执行（$SINTER）"; exit 1; }

mkdir -p "$WORK" "$RESULTS"
# 用例被复制到 $WORK 时保留它相对 ROOT 的层级，path: 依赖才仍能解析。
[ -e "$WORK/packages" ] || ln -s "$ROOT/packages" "$WORK/packages"
PATH="$(dirname "$SINTER"):$PATH"
export PATH
# Generated std modules are identical across cases; a small object cache in
# front of the C compiler removes most of the cold-build cost.
if [ -x "$ROOT/tool/cc_cache.sh" ] && [ -z "${SINTER_NO_CC_CACHE:-}" ]; then
    SINTER_CC_LAUNCHER="$ROOT/tool/cc_cache.sh"
    SINTER_CC_CACHE=${SINTER_CC_CACHE:-/tmp/sinter_cc_cache}
    export SINTER_CC_LAUNCHER SINTER_CC_CACHE
fi
# Ninja configures each tiny test project much faster than Unix Makefiles.
if [ -z "${SINTER_CMAKE_GENERATOR:-}" ] && command -v ninja >/dev/null 2>&1; then
    SINTER_CMAKE_GENERATOR=Ninja
    export SINTER_CMAKE_GENERATOR
fi
export SINTER_TEST_WORK="$WORK" SINTER SINTER_VERSION ROOT CC

pass=0
fail=0
note() { printf '%s %s\n' "$1" "$2"; }

# 生成 C 的 C 标准关口：$(1)=工程目录
#
# 只认 `error:`（-pedantic-errors 把扩展用法升级成 error），不看 warning——
# std 里有一批已知的 unused parameter，它们不是「生成的 C 不合法」。
# 用 -fsyntax-only：只要语法与语义在严格 ISO C 下成立，不需要真的链接。
check_pedantic() {
    pedantic_cc=${CC:-gcc}
    command -v "$pedantic_cc" >/dev/null 2>&1 || return 0
    # Native link libraries keep their headers in `include/`; generated C may
    # include them verbatim, so feed those directories to the syntax check.
    incs=""
    for incd in $(find "$1" -type d -name include 2>/dev/null); do
        incs="$incs -I $incd"
    done
    # Optional native dependencies used by std modules are installed in
    # versioned system prefixes on some distributions (mbedTLS 3.x).  Feed
    # those prefixes to the strict syntax check too; nonexistent paths are
    # harmless and do not change builds that do not import crypto.
    for incd in /usr/include/mbedtls3 /usr/local/include/mbedtls3; do
        [ -d "$incd" ] && incs="$incs -I $incd"
    done
    bad=""
    find "$1/build" -type f -name '*.c' -path '*gen*' 2>/dev/null | sort > "$1/ped_list.txt"
    while IFS= read -r f; do
        out=$("$pedantic_cc" -std=c17 -pedantic-errors -fsyntax-only "$f" -I "$(dirname "$f")" $incs 2>&1 |
              grep -F 'error:' | head -3)
        [ -z "$out" ] || bad="$bad
  $out"
    done < "$1/ped_list.txt"
    [ -z "$bad" ] && return 0
    printf '%s\n' "$bad"
    return 1
}

# 生成 C 的结构断言：$(1)=工程目录（copy 后的工作目录） $(2)=assert_gen.txt 路径
check_gen() {
    gen="$1/gen_all.c"
    : > "$gen"
    find "$1/build" -type f -name '*.c' -path '*gen*' 2>/dev/null | sort > "$1/gen_list.txt"
    while IFS= read -r f; do
        cat "$f" >> "$gen"
    done < "$1/gen_list.txt"
    # 生成的 CMakeLists.txt 也进语料（`sinter build` 把它放在 build/cmake/，
    # `sinter emit-cmake` 放在 build/），这样「[build] cstd 有没有真的生效」
    # 也能用同一套断言表达，不必另开一种文件。
    find "$1/build" -type f -name 'CMakeLists.txt' 2>/dev/null | sort > "$1/cfg_list.txt"
    while IFS= read -r f; do
        cat "$f" >> "$gen"
    done < "$1/cfg_list.txt"
    bad=""
    while IFS= read -r line; do
        case "$line" in ''|'#'*) continue ;; esac
        op=${line%%|*}
        pat=${line#*|}
        want=${op#??}
        n=$(grep -oF -- "$pat" "$gen" 2>/dev/null | wc -l | tr -d ' ')
        ok=1
        case "$op" in
            '<='*) [ "$n" -le "$want" ] || ok=0 ;;
            '>='*) [ "$n" -ge "$want" ] || ok=0 ;;
            '=='*) [ "$n" -eq "$want" ] || ok=0 ;;
            *) ok=0 ;;
        esac
        [ "$ok" -eq 1 ] || bad="$bad [$op 期望$want 实得$n :: $pat]"
    done < "$2"
    [ -z "$bad" ] && return 0
    printf '%s\n' "$bad"
    return 1
}

# $(1)=用例名 $(2)=源目录.  Returns 0/1; counters are owned by the driver so
# this function is also usable from a parallel worker process.
check_one() {
    cname=$1
    src=$2
    [ -d "$src" ] || { note "FAIL" "$cname: 缺少工程目录"; return 1; }
    case "$src" in
        "$ROOT"/*) rel=${src#"$ROOT/"} ;;
        *) rel=$cname ;;
    esac
    # Each case gets its own copy root.  Nested cases (tests/cases/std/x and
    # tests/cases/std/x/boundary) must not race on a shared parent directory.
    # `packages` is linked at the case root so the relative dependency paths
    # (`../../../packages/std`, etc.) resolve exactly as they do in the repo.
    dir="$WORK/.cases/$cname/$rel"
    rm -rf "$WORK/.cases/$cname"
    mkdir -p "$(dirname "$dir")"
    ln -s "$ROOT/packages" "$WORK/.cases/$cname/packages"
    cp -r "$src" "$dir"
    # Never reuse developer build trees copied along with a case: stale
    # CMakeCache/binaries would hide a real compile failure.
    find "$dir" -type d -name build -prune -exec rm -rf {} + 2>/dev/null || true
    rm -rf "$dir/build"
    log="$WORK/$cname.log"

    # A case may need to build a helper project first (e.g. a dynamic library
    # that the case links against).
    if [ -f "$dir/prebuild.sh" ]; then
        if ! ( cd "$dir" && SINTER="$SINTER" sh ./prebuild.sh ) >>"$log" 2>&1; then
            note "FAIL" "$cname: prebuild.sh 失败（$log）"
            return 1
        fi
    fi

    if [ -f "$src/expect_error.txt" ]; then
        if ( cd "$dir" && "$SINTER" build -j 2 ) >"$log" 2>&1; then
            note "FAIL" "$cname: 应当被拒绝却构建成功"
            return 1
        fi
        bad=""
        while IFS= read -r needle; do
            [ -n "$needle" ] || continue
            grep -qF -- "$needle" "$log" || bad="$bad [$needle]"
        done < "$src/expect_error.txt"
        if [ -z "$bad" ]; then
            note "PASS" "$cname (反向：诊断命中)"
            return 0
        else
            note "FAIL" "$cname: 诊断缺少 $bad"
            return 1
        fi
    fi

    if [ -f "$src/expect_run_error.txt" ]; then
        if ( cd "$dir" && "$SINTER" build --run -j 2 ) >"$log" 2>&1; then
            note "FAIL" "$cname: 应当运行期被拒绝却成功"
            return 1
        fi
        bad=""
        while IFS= read -r needle; do
            [ -n "$needle" ] || continue
            grep -qF -- "$needle" "$log" || bad="$bad [$needle]"
        done < "$src/expect_run_error.txt"
        if [ -z "$bad" ]; then
            note "PASS" "$cname (反向：运行期诊断命中)"
            return 0
        else
            note "FAIL" "$cname: 诊断缺少 $bad"
            return 1
        fi
    fi

    if ! ( cd "$dir" && "$SINTER" build --run -j 2 ) >"$log" 2>&1; then
        note "FAIL" "$cname: 构建或运行失败（$log）"
        return 1
    fi
    if ! pedbad=$(check_pedantic "$dir"); then
        note "FAIL" "$cname: 生成的 C 未通过 -std=c17 -pedantic-errors$pedbad"
        return 1
    fi
    got="$dir/got.txt"
    tr -d '\000' < "$log" | sed -n '/^----  *[^ ]*  *----$/,$p' | sed '1d' > "$got"
    if ! diff -u "$src/expect.txt" "$got" > "$dir/diff.txt" 2>&1; then
        note "FAIL" "$cname: 输出与 expect.txt 不一致（$dir/diff.txt）"
        return 1
    fi
    if [ -f "$src/expect_warn.txt" ]; then
        bad=""
        while IFS= read -r needle; do
            [ -n "$needle" ] || continue
            grep -qF -- "$needle" "$log" || bad="$bad [$needle]"
        done < "$src/expect_warn.txt"
        if [ -n "$bad" ]; then
            note "FAIL" "$cname: 诊断缺少 $bad"
            return 1
        fi
    fi
    if [ -f "$src/assert_gen.txt" ]; then
        if ! genbad=$(check_gen "$dir" "$src/assert_gen.txt"); then
            note "FAIL" "$cname: 生成 C 断言未命中$genbad"
            return 1
        fi
    fi
    # Extra checks that need the built artifacts (e.g. a shared library's
    # `.sinterlib` and stable ABI header must be consumable independently).
    if [ -f "$dir/abi_check.sh" ]; then
        if ! ( cd "$dir" && SINTER="$SINTER" CC="$CC" sh ./abi_check.sh ) >>"$log" 2>&1; then
            note "FAIL" "$cname: abi_check.sh 失败（$log）"
            return 1
        fi
    fi
    note "PASS" "$cname"
    return 0
}

# Source+compiler key.  A cached PASS means this exact tree already produced
# the recorded generated-C hash, so rebuilding it cannot change the verdict.
case_key() {
    src=$1
    if [ -d "$src" ]; then
        # Hash bytes directly: `cat` through command substitution drops NUL
        # bytes, which would let two different binary fixtures collide.
        body=$(cd "$src" && find . -type f ! -path './build/*' -exec sha256sum {} + |
               LC_ALL=C sort)
    else
        body=""
    fi
    {
        printf '%s\n' "$body"
        printf '%s\n' "$COMPILER_HASH"
        printf '%s\n' "$SINTER_VERSION" "${CC:-gcc}"
    } | sha256sum | cut -d' ' -f1
}

gen_hash() {
    d=$1
    find "$d/build" -type f \( -name '*.c' -o -name '*.h' \) -path '*gen*' 2>/dev/null |
        LC_ALL=C sort | while IFS= read -r f; do
            sha256sum "$f" | cut -d' ' -f1
        done | sha256sum | cut -d' ' -f1
}

# $(1)=用例名 $(2)=源目录.  Runs in a worker process.
run_case_worker() {
    cname=$1
    src=$2
    key=$(case_key "$src")
    cache_dir="$CACHE/$key"
    out="$RESULTS/$cname.out"
    rcfile="$RESULTS/$cname.rc"
    if [ -n "$CACHE" ] && [ -f "$cache_dir/pass" ] && [ -f "$cache_dir/out" ]; then
        cp "$cache_dir/out" "$out"
        echo 0 > "$rcfile"
        return 0
    fi
    if ( check_one "$cname" "$src" ) > "$out" 2>&1; then rc=0; else rc=1; fi
    echo "$rc" > "$rcfile"
    if [ "$rc" -eq 0 ] && [ -n "$CACHE" ]; then
        mkdir -p "$cache_dir"
        cp "$out" "$cache_dir/out"
        case "$src" in
            "$ROOT"/*) rel=${src#"$ROOT/"} ;;
            *) rel=$cname ;;
        esac
        gen_hash "$WORK/$rel" > "$cache_dir/genhash" 2>/dev/null || true
        : > "$cache_dir/pass"
    fi
    return "$rc"
}

if [ "${1:-}" = "--worker" ]; then
    shift
    run_case_worker "$1" "$2"
    exit $?
fi
if [ "${1:-}" = "--worker-batch" ]; then
    shift
    while [ "$#" -ge 2 ]; do
        run_case_worker "$1" "$2"
        shift 2
    done
    exit 0
fi

# Build the work list: independent examples/cases only.  The seed/selfhost
# and the stage2->stage3 fixpoint stay serial below / in check_sinter.sh.
: > "$WORK/cases.list"
for name in hello collections broken; do
    printf '%s\t%s\n' "$name" "$ROOT/examples/$name" >> "$WORK/cases.list"
done
for d in "$ROOT"/tests/cases/* $(find "$ROOT/tests/cases/std" -mindepth 1 -maxdepth 3 -type d 2>/dev/null | sort); do
    [ -d "$d" ] || continue
    # A case root owns sinter.toml.  This excludes nested helper packages such
    # as dynlib/lib/ while still discovering tests/cases/std/<module>/ suites.
    [ -f "$d/sinter.toml" ] || continue
    rel=${d#"$ROOT/tests/cases/"}
    cname=$(printf '%s' "$rel" | tr '/' '_')
    printf '%s\t%s\n' "$cname" "$d" >> "$WORK/cases.list"
done
# xargs word-splits on the tab; case names and repository paths contain no
# whitespace.  Each worker owns its own copy/log/result files.
# Batch several cases per worker process: shell startup dominated the
# fully-cached path when every case got its own `sh` process.  Warm runs
# (nothing changed since the last green suite) use bigger batches.
BATCH=2
STAMP="$CACHE/.stamp"
if [ -n "$CACHE" ] && [ -f "$STAMP" ] && [ ! "$SINTER" -nt "$STAMP" ] && [ ! "$ROOT/VERSION" -nt "$STAMP" ]; then
    if [ -z "$(find "$ROOT/tests/cases" "$ROOT/examples" "$ROOT/packages" -type f ! -path '*/build/*' -newer "$STAMP" -print -quit 2>/dev/null)" ]; then
        BATCH=48
    fi
fi
if [ -n "${SINTER_TEST_FILTER:-}" ]; then
    # Match the case name only: list lines are `name<TAB>path`, so an anchored
    # expression such as ^(aes|json)$ must not see the path suffix.
    awk -F '\t' -v re="$SINTER_TEST_FILTER" '$1 ~ re { print }' "$WORK/cases.list" > "$WORK/cases.filtered"
    mv "$WORK/cases.filtered" "$WORK/cases.list"
fi
tr '\t' ' ' < "$WORK/cases.list" | xargs -P "$JOBS" -n "$BATCH" sh "$0" --worker-batch
while IFS='	' read -r cname src; do
    [ -n "$cname" ] || continue
    if [ -f "$RESULTS/$cname.rc" ]; then
        cat "$RESULTS/$cname.out"
        if [ "$(cat "$RESULTS/$cname.rc")" -eq 0 ]; then
            pass=$((pass + 1))
        else
            fail=$((fail + 1))
        fi
    else
        note "FAIL" "$cname: worker 未返回结果"
        fail=$((fail + 1))
    fi
done < "$WORK/cases.list"

# ---- self-compiling seed ------------------------------------------------
if [ -z "${SINTER_SKIP_SEED:-}" ] && [ -d "$ROOT/src/seed" ] && [ -f "$ROOT/tests/check_seed.sh" ]; then
    if sh "$ROOT/tests/check_seed.sh" "$SINTER" > "$WORK/seed.log" 2>&1; then
        note PASS "compiler seed (self-compiling fixpoint)"
        pass=$((pass + 1))
    else
        note FAIL "compiler seed（$WORK/seed.log）"
        tail -20 "$WORK/seed.log"
        fail=$((fail + 1))
    fi
elif [ -f "$ROOT/tests/check_seed.sh" ]; then
    note "SKIP" "compiler seed (缺少 src/seed 目录)"
fi

# ---- self-host bootstrap -------------------------------------------------
if [ -z "${SINTER_SKIP_SELFHOST:-}" ] && [ -d "$ROOT/selfhost" ] && [ -f "$ROOT/tests/check_selfhost.sh" ]; then
    if sh "$ROOT/tests/check_selfhost.sh" "$SINTER" > "$WORK/selfhost.log" 2>&1; then
        note PASS "selfhost (frontend + C backend + LSP)"
        pass=$((pass + 1))
    else
        note FAIL "selfhost（$WORK/selfhost.log）"
        tail -20 "$WORK/selfhost.log"
        fail=$((fail + 1))
    fi
elif [ -f "$ROOT/tests/check_selfhost.sh" ]; then
    note "SKIP" "selfhost (缺少 selfhost 目录)"
fi

if [ "$fail" -eq 0 ] && [ -n "$CACHE" ] && [ -z "${SINTER_TEST_FILTER:-}" ]; then
    mkdir -p "$CACHE"
    : > "$STAMP"
fi

echo
echo "通过 $pass，失败 $fail"
[ "$fail" -eq 0 ]
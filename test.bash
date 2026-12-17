#!/bin/bash
# SPDX-FileCopyrightText: 2026 Akira Niitsuma
# SPDX-License-Identifier: MIT

check_error() {
    out=$(mktemp)
    err=$(mktemp)
    "$@" > "$out" 2> "$err"
    status=$?
    if [ "$status" -ne 2 ]; then
        echo "NG: exit=$status ($*)" >&2
        rm -f "$out" "$err"
        exit 1
    fi
    if [ -s "$out" ]; then
        echo "NG: stdout is not empty ($*)" >&2
        rm -f "$out" "$err"
        exit 1
    fi
    if [ ! -s "$err" ] || grep -q "Traceback" "$err"; then
        echo "NG: invalid stderr ($*)" >&2
        rm -f "$out" "$err"
        exit 1
    fi
    rm -f "$out" "$err"
}

# 1. サンプルデータの全行一致テスト
expected=$(cat << 'EOT'
balance
chest 7.0 53.8
back 3.0 23.1
shoulders 0.0 0.0
arms 0.0 0.0
legs 3.0 23.1
abs 0.0 0.0
low shoulders
recovery
chest 0 REST
back 2 OK
shoulders - NONE
arms - NONE
legs 1 REST
abs - NONE
EOT
)
out=$(./kintore_log < examples/workouts.txt)
if [ "$out" != "$expected" ]; then
    echo "NG: examples/workouts.txt output mismatch" >&2
    exit 1
fi

# 2. 単一行入力
out=$(echo "2026-11-20 squat legs 5" | ./kintore_log)
echo "$out" | grep -q "^legs 5.0 100.0$" || { echo "NG: single line legs" >&2; exit 1; }
echo "$out" | grep -q "^low chest$" || { echo "NG: single line low" >&2; exit 1; }
echo "$out" | grep -q "^legs 0 REST$" || { echo "NG: single line recovery" >&2; exit 1; }
echo "$out" | grep -q "^chest - NONE$" || { echo "NG: single line NONE" >&2; exit 1; }

# 3. 空行混在・日付順不同・同日同部位の合算・回復日数境界（1日=REST, 2日=OK）
input=$(cat << 'EOT'

2026-11-22 pull_up back 2
2026-11-20 bench chest 2

2026-11-21 curl arms 1
2026-11-22 row back 3
EOT
)
out=$(./kintore_log <<< "$input")
echo "$out" | grep -q "^back 5.0 62.5$" || { echo "NG: merged back" >&2; exit 1; }
echo "$out" | grep -q "^chest 2.0 25.0$" || { echo "NG: merged chest" >&2; exit 1; }
echo "$out" | grep -q "^arms 1.0 12.5$" || { echo "NG: merged arms" >&2; exit 1; }
echo "$out" | grep -q "^low shoulders$" || { echo "NG: merged low" >&2; exit 1; }
echo "$out" | grep -q "^chest 2 OK$" || { echo "NG: boundary 2 days" >&2; exit 1; }
echo "$out" | grep -q "^arms 1 REST$" || { echo "NG: boundary 1 day" >&2; exit 1; }
echo "$out" | grep -q "^back 0 REST$" || { echo "NG: boundary 0 day" >&2; exit 1; }

# 4. --help テスト（終了コード0・標準出力に使い方・標準エラーが空）
help_out=$(mktemp)
help_err=$(mktemp)
./kintore_log --help > "$help_out" 2> "$help_err"
help_status=$?
if [ "$help_status" -ne 0 ] || [ ! -s "$help_out" ] || [ -s "$help_err" ]; then
    echo "NG: --help failed (status=$help_status)" >&2
    rm -f "$help_out" "$help_err"
    exit 1
fi
grep -q -- "--graph" "$help_out" || {
    echo "NG: --help output missing --graph" >&2
    rm -f "$help_out" "$help_err"
    exit 1
}
rm -f "$help_out" "$help_err"

# 5. パイプ連携テスト
pipe_err=$(mktemp)
pipe_out=$(./kintore_log < examples/workouts.txt 2> "$pipe_err" | head -n 1)
if [ "$pipe_out" != "balance" ] || [ -s "$pipe_err" ]; then
    echo "NG: pipe test failed" >&2
    rm -f "$pipe_err"
    exit 1
fi
rm -f "$pipe_err"

# 6. 異常系テスト（終了コード2・標準出力が空・Tracebackなし）
check_error ./kintore_log < /dev/null
check_error ./kintore_log < <(printf '\n   \n')
check_error ./kintore_log <<< "2026/11/20 bench chest 3"
check_error ./kintore_log <<< "2026-02-30 bench chest 3"
check_error ./kintore_log <<< "2026-1-5 bench chest 3"
check_error ./kintore_log <<< "2026-11-20 bench neck 3"
check_error ./kintore_log <<< "2026-11-20 bench chest abc"
check_error ./kintore_log <<< "2026-11-20 bench chest ３"
check_error ./kintore_log <<< "2026-11-20 bench chest 3_0"
check_error ./kintore_log <<< "2026-11-20 bench chest +3"
check_error ./kintore_log <<< "2026-11-20 bench chest 0"
check_error ./kintore_log <<< "2026-11-20 bench chest -2"
check_error ./kintore_log <<< "2026-11-20 bench chest 1.5"
check_error ./kintore_log <<< "2026-11-20 bench chest"
check_error ./kintore_log <<< "2026-11-20 bench chest 3 extra"
check_error ./kintore_log < <(printf "2026-11-20 bench chest 3\n2026-11-21 bad line\n")
check_error ./kintore_log < <(printf '\xff\xfe\n')

# 7. オプション異常系テスト
check_error ./kintore_log --graph < /dev/null
check_error ./kintore_log --unknown < /dev/null

# 8. --graph テスト（matplotlibがない環境ではSKIP）
if python3 -c "import matplotlib" 2>/dev/null; then
    graph_file=$(mktemp --suffix=.png)
    graph_out=$(mktemp)
    graph_err=$(mktemp)
    ./kintore_log --graph "$graph_file" < examples/workouts.txt > "$graph_out" 2> "$graph_err"
    graph_status=$?
    if [ "$graph_status" -ne 0 ]; then
        echo "NG: --graph exit=$graph_status" >&2
        rm -f "$graph_file" "$graph_out" "$graph_err"
        exit 1
    fi
    if [ -s "$graph_out" ]; then
        echo "NG: --graph stdout is not empty" >&2
        rm -f "$graph_file" "$graph_out" "$graph_err"
        exit 1
    fi
    if [ -s "$graph_err" ]; then
        echo "NG: --graph stderr is not empty" >&2
        rm -f "$graph_file" "$graph_out" "$graph_err"
        exit 1
    fi
    if [ ! -s "$graph_file" ]; then
        echo "NG: --graph output file is empty" >&2
        rm -f "$graph_file" "$graph_out" "$graph_err"
        exit 1
    fi
    python3 -c 'import sys; assert open(sys.argv[1], "rb").read(8) == b"\x89PNG\r\n\x1a\n"' "$graph_file" || {
        echo "NG: --graph output is not a valid PNG" >&2
        rm -f "$graph_file" "$graph_out" "$graph_err"
        exit 1
    }
    rm -f "$graph_file" "$graph_out" "$graph_err"

    check_error ./kintore_log --graph /no/such/dir/out.png < examples/workouts.txt
else
    echo "SKIP: matplotlib not installed"
fi


# セット数上限の境界値（1000は通る）
out=$(echo "2026-11-20 bench chest 1000" | ./kintore_log)
echo "$out" | grep -q "^chest 1000.0 100.0$" || { echo "max sets boundary failed" >&2; exit 1; }

# セット数上限超過・巨大数値（1001・400桁・5000桁で例外を出さずに終了コード2）
big400=$(printf '1%.0s' {1..400})
big5000=$(printf '1%.0s' {1..5000})
for bad in 1001 "$big400" "$big5000"; do
    out_f=$(mktemp)
    err_f=$(mktemp)
    echo "2026-11-20 bench chest $bad" | ./kintore_log > "$out_f" 2> "$err_f"
    st=$?
    if [ "$st" -ne 2 ] || [ -s "$out_f" ] || [ ! -s "$err_f" ] || grep -q "Traceback" "$err_f"; then
        echo "huge sets check failed (len=${#bad}, exit=$st)" >&2
        rm -f "$out_f" "$err_f"
        exit 1
    fi
    rm -f "$out_f" "$err_f"
done

echo OK

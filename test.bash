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
echo "$out" | grep -q "^legs 5.0 100.0$" || exit 1
echo "$out" | grep -q "^low chest$" || exit 1
echo "$out" | grep -q "^legs 0 REST$" || exit 1
echo "$out" | grep -q "^chest - NONE$" || exit 1

# 3. 空行混在・日付順不同・同日同部位の合算・回復日数境界（1日=REST, 2日=OK）
input=$(cat << 'EOT'

2026-11-22 pull_up back 2
2026-11-20 bench chest 2

2026-11-21 curl arms 1
2026-11-22 row back 3
EOT
)
out=$(./kintore_log <<< "$input")
echo "$out" | grep -q "^back 5.0 62.5$" || exit 1
echo "$out" | grep -q "^chest 2.0 25.0$" || exit 1
echo "$out" | grep -q "^arms 1.0 12.5$" || exit 1
echo "$out" | grep -q "^low shoulders$" || exit 1
echo "$out" | grep -q "^chest 2 OK$" || exit 1
echo "$out" | grep -q "^arms 1 REST$" || exit 1
echo "$out" | grep -q "^back 0 REST$" || exit 1

# 4. パイプ連携テスト
pipe_err=$(mktemp)
pipe_out=$(./kintore_log < examples/workouts.txt 2> "$pipe_err" | head -n 1)
if [ "$pipe_out" != "balance" ] || [ -s "$pipe_err" ]; then
    rm -f "$pipe_err"
    exit 1
fi
rm -f "$pipe_err"

# 5. 異常系テスト（終了コード2・標準出力が空・Tracebackなし）
check_error ./kintore_log < /dev/null
check_error ./kintore_log < <(printf '\n   \n')
check_error ./kintore_log <<< "2026/11/20 bench chest 3"
check_error ./kintore_log <<< "2026-02-30 bench chest 3"
check_error ./kintore_log <<< "2026-1-5 bench chest 3"
check_error ./kintore_log <<< "2026-11-20 bench neck 3"
check_error ./kintore_log <<< "2026-11-20 bench chest abc"
check_error ./kintore_log <<< "2026-11-20 bench chest ３"
check_error ./kintore_log <<< "2026-11-20 bench chest 0"
check_error ./kintore_log <<< "2026-11-20 bench chest -2"
check_error ./kintore_log <<< "2026-11-20 bench chest 1.5"
check_error ./kintore_log <<< "2026-11-20 bench chest"
check_error ./kintore_log <<< "2026-11-20 bench chest 3 extra"
check_error ./kintore_log < <(printf "2026-11-20 bench chest 3\n2026-11-21 bad line\n")
check_error ./kintore_log < <(printf '\xff\xfe\n')

# 6. --graph 正常系テスト（PNG出力・標準出力/エラーが空）
graph_file=$(mktemp --suffix=.png)
graph_out=$(mktemp)
graph_err=$(mktemp)
./kintore_log --graph "$graph_file" < examples/workouts.txt > "$graph_out" 2> "$graph_err"
if [ $? -ne 0 ] || [ -s "$graph_out" ] || [ -s "$graph_err" ] || [ ! -s "$graph_file" ]; then
    rm -f "$graph_file" "$graph_out" "$graph_err"
    exit 1
fi
python3 -c 'import sys; assert open(sys.argv[1], "rb").read(8) == b"\x89PNG\r\n\x1a\n"' "$graph_file" || {
    rm -f "$graph_file" "$graph_out" "$graph_err"
    exit 1
}
rm -f "$graph_file" "$graph_out" "$graph_err"

# 7. --graph・オプション異常系テスト
check_error ./kintore_log --graph < /dev/null
check_error ./kintore_log --unknown < /dev/null
check_error ./kintore_log --graph /no/such/dir/out.png < examples/workouts.txt

echo OK

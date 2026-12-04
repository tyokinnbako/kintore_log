#!/bin/bash
# SPDX-FileCopyrightText: 2026 Akira Niitsuma
# SPDX-License-Identifier: MIT

out=$(./kintore_log < examples/workouts.txt)

echo "$out" | grep -q "chest 7.0 53.8" || exit 1
echo "$out" | grep -q "low shoulders" || exit 1
echo "$out" | grep -q "back 2 OK" || exit 1

out=$(echo "2026-11-20 squat legs 5" | ./kintore_log)

echo "$out" | grep -q "legs 5.0 100.0" || exit 1
echo "$out" | grep -q "low chest" || exit 1
echo "$out" | grep -q "legs 0 休め" || exit 1

./kintore_log < /dev/null 2> /dev/null
if [ $? -ne 2 ]; then
    exit 1
fi

echo "2026/11/20 bench chest 3" | ./kintore_log 2> /dev/null
if [ $? -ne 2 ]; then
    exit 1
fi

echo "2026-02-30 bench chest 3" | ./kintore_log 2> /dev/null
if [ $? -ne 2 ]; then
    exit 1
fi

echo "2026-11-20 bench neck 3" | ./kintore_log 2> /dev/null
if [ $? -ne 2 ]; then
    exit 1
fi

echo "2026-11-20 bench chest abc" | ./kintore_log 2> /dev/null
if [ $? -ne 2 ]; then
    exit 1
fi

echo "2026-11-20 bench chest 0" | ./kintore_log 2> /dev/null
if [ $? -ne 2 ]; then
    exit 1
fi

echo "2026-11-20 bench chest" | ./kintore_log 2> /dev/null
if [ $? -ne 2 ]; then
    exit 1
fi

echo OK

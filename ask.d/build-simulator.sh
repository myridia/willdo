#!/bin/sh
# id: 5
# group: BUILD
# desc: Build - simulator app
. "$(dirname "$0")/lib.sh"

build_simulator
printf 'ok    %s\n' "$(simulator_app)"

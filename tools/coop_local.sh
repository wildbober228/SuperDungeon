#!/usr/bin/env bash
# Два окна игры рядом на одной машине: хост слева, гость справа.
# Лишние аргументы уходят гостю (DevCli), например: tools/coop_local.sh --hurt=90@15
R=/home/wildbober/Redot/26.3/redot.linuxbsd.editor.x86_64
P=/home/wildbober/ForDanikProd
"$R" --path "$P" --position 0,40 --resolution 960x540 -- --host --name=Хост &
sleep 1.5
"$R" --path "$P" --position 960,40 --resolution 960x540 -- --join=127.0.0.1 --name=Гость "$@" &
wait

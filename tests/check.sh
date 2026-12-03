#!/bin/sh
# Проверка перед коммитом: синтаксис всех скриптов src (клиентские в тестах не запускаются, ошибка в одном ломает весь интерфейс) + юнит-тесты.
cd "$(dirname "$0")/.." || exit 1
bad=0
for f in $(find src -name '*.luau'); do
	# SyntaxError и неизвестные переменные (опечатка/потерянный local); глобалы Roblox API пропускаем
	out=$(luau-analyze "$f" 2>&1 | grep -E "SyntaxError|Unknown global" | grep -vE "Unknown global '(game|workspace|script|Enum|Instance|Vector[23]|Vector[23]int16|CFrame|Color3|UDim2?|Rect|Ray|Region3|Random|Font|TweenInfo|NumberRange|NumberSequence(Keypoint)?|ColorSequence(Keypoint)?|BrickColor|Axes|Faces|OverlapParams|Content|RaycastParams|DateTime|PhysicsService|task|typeof|warn|require|wait|tick|time|os|utf8|buffer)'")
	if [ -n "$out" ]; then
		echo "$out"
		bad=1
	fi
done
if [ "$bad" = 1 ]; then
	echo "СИНТАКСИЧЕСКАЯ ОШИБКА в src — коммит отклонён"
	exit 1
fi
luau tests/run.luau || exit 1

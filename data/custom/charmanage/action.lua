-- Name change scroll (5140): explains the Rename button (data/custom/charmanage/lib.lua).
function onUse(player, item, fromPosition, target, toPosition, isHotkey)
	return CharManage.useScroll(player, item)
end

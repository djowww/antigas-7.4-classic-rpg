local combat = Combat()
combat:setParameter(COMBAT_PARAM_TYPE, COMBAT_PHYSICALDAMAGE)
combat:setParameter(COMBAT_PARAM_DISTANCEEFFECT, CONST_ANI_POISONARROW)
combat:setParameter(COMBAT_PARAM_BLOCKARMOR, true)
function onGetFormulaValues(player, skill, attack, factor)
	local value = attack
	if factor > 1 then
		value = value + math.floor(2 * value / 10)
	elseif factor < 1 then
		value = value - math.floor(4 * value / 10)
	end
	local s = player:getEffectiveSkillLevel(SKILL_DISTANCE)
	local roll = math.floor((math.random(0, 99) + math.random(0, 99)) / 2)
	return -math.floor(value * (5 * s + 50) * roll / 10000)
end

combat:setCallback(CALLBACK_PARAM_SKILLVALUE, "onGetFormulaValues")

local condition = Condition(CONDITION_POISON)
condition:setParameter(CONDITION_PARAM_DELAYED, true)
condition:addDamage(4, 4000, -3)
condition:addDamage(9, 4000, -2)
condition:addDamage(20, 4000, -1)
combat:setCondition(condition)

function onUseWeapon(player, variant)
	return combat:execute(player, variant)
end
-- Badges and milestones (#324): a spec badge's badgeId is a publish-time placeholder, the
-- Badges service awards them on marked moments and Milestones.start tracks each save's
-- achievement progress against the rebirth board. Moved out of init.server.luau, which
-- sits at Luau's 200-local-register ceiling (#1756).
local MetaServer = {}

-- ctx: Config, saves, badges (Framework.Badges), Milestones (Framework.Milestones),
-- badgeService, board (the topRebirths leaderboard). Returns { leave } for PlayerRemoving.
function MetaServer.start(ctx: any)
	local Config, saves = ctx.Config, ctx.saves

	-- Badges award on marked moments (#324); badgeId is a placeholder until publish
	-- creates it.
	local badgeIds: { [string]: number } = {}
	local badgeDefs: { any } = Config.badges or {}
	for _, badge in badgeDefs do
		badgeIds[badge.id] = badge.badgeId or 0
	end
	local badges = ctx.badges.new(badgeIds, {
		userHasBadge = function(userId, badgeId)
			return ctx.badgeService:UserHasBadgeAsync(userId, badgeId)
		end,
		awardBadge = function(userId, badgeId)
			return ctx.badgeService:AwardBadgeAsync(userId, badgeId)
		end,
	})
	ctx.Milestones.start({
		config = Config,
		saves = saves,
		badges = badges,
		leaderboards = { topRebirths = ctx.board },
	})

	return {
		leave = function(player: Player)
			ctx.Milestones.forget(player)
			badges.forget(player)
		end,
	}
end

return MetaServer

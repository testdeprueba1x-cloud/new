-- Luanti Main Menu Redesign
-- Game Chooser View Component (Formspec Version 7)

local view_games = {}

local function get_world_counts()
	local counts = {}
	if not menudata.worldlist then return counts end
	local list = (menudata.worldlist.get_raw_list and menudata.worldlist:get_raw_list()) or menudata.worldlist:get_list() or {}
	for _, w in ipairs(list) do
		if w.gameid then
			local norm = pkgmgr.normalize_game_id(w.gameid)
			counts[norm] = (counts[norm] or 0) + 1
		end
	end
	return counts
end

local function get_world_count_for_game(gameid, counts)
	if not gameid then return 0 end
	local norm = pkgmgr.normalize_game_id(gameid)
	if counts then
		return counts[norm] or 0
	end
	if not menudata.worldlist then return 0 end
	local count = 0
	local list = (menudata.worldlist.get_raw_list and menudata.worldlist:get_raw_list()) or menudata.worldlist:get_list() or {}
	for _, w in ipairs(list) do
		if w.gameid and pkgmgr.normalize_game_id(w.gameid) == norm then
			count = count + 1
		end
	end
	return count
end

local function get_game_description(game)
	if not game then return "" end
	if game._cached_desc then
		return game._cached_desc
	end
	if game.description and game.description ~= "" then
		game._cached_desc = game.description
		return game.description
	end
	if game.desc and game.desc ~= "" then
		game._cached_desc = game.desc
		return game.desc
	end
	if game.path then
		local conf = Settings(game.path .. "/game.conf")
		local d = conf and conf:get("description")
		if d and d ~= "" then
			game._cached_desc = d
			return d
		end
	end
	local def = fgettext("No description provided for this game.")
	game._cached_desc = def
	return def
end

local function get_quick_connect_icon(session_type, s_addr, s_port, rw_game)
	local menupath = custom_menupath or core.get_mainmenu_path()
	local sep = (menupath:sub(-1) == "/" or menupath:sub(-1) == "\\") and "" or (DIR_DELIM or "/")
	local tex_dir = menupath .. sep .. "textures" .. (DIR_DELIM or "/")

	if session_type == "server" and s_addr and s_addr ~= "" then
		local clean_addr = s_addr:lower():gsub("%s+", "")
		-- 1. Localhost / Loopback
		if clean_addr == "127.0.0.1" or clean_addr == "localhost" or clean_addr == "::1" or clean_addr == "0.0.0.0" or clean_addr:find("^127%.") then
			return tex_dir .. "icon_localhost.png"
		end
		-- 2. LAN / Private Subnets (192.168.x, 10.x, 172.16-31.x, .local)
		if clean_addr:find("^192%.168%.") or clean_addr:find("^10%.") or clean_addr:match("%.local$") then
			return tex_dir .. "icon_lan_server.png"
		end
		local oct1, oct2 = clean_addr:match("^(%d+)%.(%d+)%.")
		if oct1 == "172" then
			local o2 = tonumber(oct2)
			if o2 and o2 >= 16 and o2 <= 31 then
				return tex_dir .. "icon_lan_server.png"
			end
		end
		-- 3. Favorite Server
		if serverlistmgr and serverlistmgr.get_favorites then
			local favs = serverlistmgr.get_favorites() or {}
			for _, f in ipairs(favs) do
				local f_addr = (f.address or ""):lower():gsub("%s+", "")
				if f_addr == clean_addr and (not s_port or not f.port or tonumber(f.port) == tonumber(s_port)) then
					return tex_dir .. "icon_favorite_server.png"
				end
			end
		end
		-- 4. Default Remote Server
		return tex_dir .. "icon_remote_server.png"
	end

	-- Local singleplayer game / world
	if rw_game and (rw_game.menuicon_path or "") ~= "" then
		local f = io.open(rw_game.menuicon_path, "r")
		if f then
			f:close()
			return rw_game.menuicon_path
		end
	end
	return tex_dir .. "icon_local_game.png"
end
view_games.get_quick_connect_icon = get_quick_connect_icon

function view_games.render(st, th)
	if not pkgmgr.games then
		pkgmgr.load_all()
	end

	local fs = {}
	table.insert(fs, "container[3.3,0]")

	-- Main content background (Width: 18.3, Height: 12.0)
	table.insert(fs, string.format("box[0,0;18.3,12.0;%s]", th.colors.backdrop))

	----------------------------------------------------------------------------
	-- Top Row: Host Game | Join Game | Quick-Resume Hero Card
	----------------------------------------------------------------------------
	table.insert(fs, th.voxel_box(0.35, 0.25, 17.65, 1.35, th.colors.card_bg))

	-- Find recent session for 1-click Resume Adventure
	local session_type = core.settings:get("mainmenu_last_session_type")
	if not session_type then
		local s_addr = core.settings:get("mainmenu_last_server_address") or core.settings:get("address")
		if s_addr and s_addr ~= "" then
			session_type = "server"
		else
			session_type = "local"
		end
	end

	local has_resume = false

	if session_type == "server" then
		local s_addr = core.settings:get("mainmenu_last_server_address") or core.settings:get("address")
		local s_port = tonumber(core.settings:get("mainmenu_last_server_port") or core.settings:get("remote_port")) or 30000
		local s_name = core.settings:get("mainmenu_last_server_name")
		if s_addr and s_addr ~= "" then
			if not s_name or s_name == "" or s_name == s_addr then
				if s_addr == "127.0.0.1" or s_addr:lower() == "localhost" or s_addr == "::1" then
					s_name = "Localhost Server"
				else
					if serverlistmgr and serverlistmgr.servers then
						for _, s in ipairs(serverlistmgr.servers) do
							if s.address == s_addr and s.port == s_port and s.name and s.name ~= "" then
								s_name = s.name
								break
							end
						end
					end
					if (not s_name or s_name == "") and serverlistmgr and serverlistmgr.get_favorites then
						for _, s in ipairs(serverlistmgr.get_favorites()) do
							if s.address == s_addr and s.port == s_port and s.name and s.name ~= "" then
								s_name = s.name
								break
							end
						end
					end
				end
			end

			local display_name = (s_name and s_name ~= "") and s_name or s_addr
			if display_name == "127.0.0.1" or display_name:lower() == "localhost" or display_name == "::1" then
				display_name = "Localhost Server"
			end
			local player_name = core.settings:get("name") or (st and st.player_name) or "Player"
			local s_icon = get_quick_connect_icon("server", s_addr, s_port, nil)
			local sub_text = player_name .. " @ " .. s_addr .. ":" .. tostring(s_port)
			if #sub_text > 40 then
				sub_text = sub_text:sub(1, 39) .. "…"
			end

			table.insert(fs, th.button_primary(14.65, 0.45, 2.95, 0.95, "btn_resume_adventure", fgettext("▶ RESUME"), fgettext("Connect and resume playing on '$1'", display_name)))
			has_resume = true
		end
	end

	if not has_resume then
		local recent_world = nil
		if menudata.worldlist then
			local last_raw = tonumber(core.settings:get("mainmenu_last_selected_world"))
			if last_raw and last_raw > 0 and menudata.worldlist.get_raw_element and menudata.worldlist:get_raw_element(last_raw) then
				recent_world = menudata.worldlist:get_raw_element(last_raw)
			else
				local wlist = (menudata.worldlist.get_raw_list and menudata.worldlist:get_raw_list()) or menudata.worldlist:get_list()
				if wlist and #wlist > 0 then
					recent_world = wlist[1]
				end
			end
		end

		if recent_world then
			local rw_game = pkgmgr.find_by_gameid(recent_world.gameid)
			local rw_gtitle = (rw_game and rw_game.title) or recent_world.gameid
			local rw_icon = get_quick_connect_icon("local", nil, nil, rw_game)

			table.insert(fs, th.button_primary(14.65, 0.45, 2.95, 0.95, "btn_resume_adventure", fgettext("▶ RESUME"), fgettext("Continue playing your most recent world immediately")))
			has_resume = true
		end
	end

	if not has_resume then
		table.insert(fs, th.button_secondary(8.3, 0.45, 9.45, 0.92, "open_settings", fgettext("Settings & Preferences"), fgettext("Configure engine, graphics, and controls")))
	end

	----------------------------------------------------------------------------
       -- Expandable Game Details Modal Overlay (if open)
	----------------------------------------------------------------------------
	if detailed_game_obj then
		table.insert(fs, string.format("box[0,0;18.3,12.0;%s]", th.colors.card_expanded_bg)) -- backdrop overlay
		table.insert(fs, th.voxel_box(3.15, 1.5, 12.0, 9.0, th.colors.card_bg, th.colors.brand_green, th.colors.brand_green_dark))
		table.insert(fs, string.format("box[3.15,1.5;12.0,0.06;%s]", th.colors.brand_green_hover))

		local d_title = detailed_game_obj.title or detailed_game_obj.id
		local d_author = detailed_game_obj.author or fgettext("Unknown")
		local d_desc = get_game_description(detailed_game_obj)
		local d_icon = defaulttexturedir .. "logo.png"
		if (detailed_game_obj.menuicon_path or "") ~= "" then
			d_icon = detailed_game_obj.menuicon_path
		elseif (detailed_game_obj.icon_path or "") ~= "" then
			d_icon = detailed_game_obj.icon_path
		end

		table.insert(fs, string.format("image[3.55,1.85;1.8,1.8;%s]", core.formspec_escape(d_icon)))
		table.insert(fs, string.format("label[5.65,2.10;%s]", core.formspec_escape(d_title)))
		table.insert(fs, string.format("label[5.65,2.60;%s: %s | %s: %s]",
			core.formspec_escape(fgettext("Author")), core.formspec_escape(d_author),
			core.formspec_escape(fgettext("Game ID")), core.formspec_escape(detailed_game_obj.id)))

		-- Description Textarea
		table.insert(fs, th.voxel_box(3.55, 3.90, 11.2, 5.2, th.colors.card_inner_bg))
		table.insert(fs, string.format("label[3.75,4.15;%s]", core.formspec_escape(fgettext("Game Description & Information:"))))
		table.insert(fs, string.format("textarea[3.75,4.60;10.8,4.3;;;%s]", core.formspec_escape(d_desc)))

		local is_d_active = (active_game_obj and active_game_obj.id == detailed_game_obj.id)
			or (detailed_game_obj.id == current_game_id)
			or (pkgmgr and pkgmgr.normalize_game_id and current_game_id and pkgmgr.normalize_game_id(detailed_game_obj.id) == pkgmgr.normalize_game_id(current_game_id))
		if not is_d_active then
			local sel_name = "btn_choose_game_" .. detailed_game_obj.id
			table.insert(fs, th.button_primary(3.55, 9.40, 6.8, 0.85, sel_name, fgettext("ACTIVATE GAME")))
		end
		local close_x = is_d_active and 3.55 or 10.65
		local close_w = is_d_active and 11.2 or 4.10
		table.insert(fs, th.button_secondary(close_x, 9.40, close_w, 0.85, "btn_close_game_details", fgettext("✕ Close")))
	end

	table.insert(fs, "container_end[]")
	return table.concat(fs, "")
end

return view_games


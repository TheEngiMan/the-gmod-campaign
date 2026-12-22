
local PLUGIN = PLUGIN
local PLAYER = FindMetaTable("Player")

if CLIENT then
    local ambientTimer = "ixAmbientMusic"

    local function RandomTrackGap()
        return math.random(ix.option.Get("ambientMusicIntMin", 120), ix.option.Get("ambientMusicIntMax", 300))
    end

    -- starts the ambient music and associated timer. once ran, will keep going until stopped by an external source
    function PLAYER:AmbientMusicStart()
        if !ix.config.Get("allowAmbientMusic", true) or !ix.option.Get("ambientMusicEnable", true) then return end  -- disable
        if timer.Exists(ambientTimer) then return end                                                              -- already on
        if !PLUGIN.ambientTracks or #PLUGIN.ambientTracks < 1 then return end                                       -- no tracks

        local index = 0
        local tracks = table.Copy(PLUGIN.ambientTracks) -- have to copy here so that shuffle doesnt also act on ambientTracks; think the normal declaration just makes tracks a pointer?
        table.Shuffle(tracks)

        timer.Create(ambientTimer, RandomTrackGap(), 0, function()
            if !IsValid(self) or !timer.Exists(ambientTimer) then return end

            -- Start the gap when the channel actually finishes.
            local currentChannel = self.ambientMusicChannel
            if currentChannel then
                if !IsValid(currentChannel) or currentChannel:GetState() == GMOD_CHANNEL_STOPPED then
                    self:AmbientMusicStop(true)
                end
                return
            end

            if self.ambientMusicLoad then return end
            if hook.Run("CanPlayAmbientMusic", self) == false then
                timer.Adjust(ambientTimer, RandomTrackGap())
                return
            end

            index = index + 1
            if index > #tracks then
                index = 1
                table.Shuffle(tracks)
            end

            local request = {}
            self.ambientMusicLoad = request

            sound.PlayFile("sound/" .. tracks[index], "noplay", function(channel)
                if !IsValid(self) or self.ambientMusicLoad != request then
                    if IsValid(channel) then channel:Stop() end
                    return
                end

                self.ambientMusicLoad = nil
                if !IsValid(channel) or hook.Run("CanPlayAmbientMusic", self) == false then
                    if IsValid(channel) then channel:Stop() end
                    timer.Adjust(ambientTimer, RandomTrackGap())
                    return
                end

                self.ambientMusicChannel = channel
                channel:SetVolume(ix.option.Get("ambientMusicVolume", 100) / 100)
                channel:Play()
                timer.Adjust(ambientTimer, 1)
            end)
        end)
    end

    -- stops the currently playing ambient track and removes the timer until re-enabled (unless keepTimer is true)
    function PLAYER:AmbientMusicStop(keepTimer)
        local hadTrack = self.ambientMusicLoad or self.ambientMusicChannel
        self.ambientMusicLoad = nil
        if IsValid(self.ambientMusicChannel) then
            self.ambientMusicChannel:Stop()
        end
        self.ambientMusicChannel = nil

        if !keepTimer then
            timer.Remove(ambientTimer)
        elseif hadTrack then
            timer.Adjust(ambientTimer, RandomTrackGap())
        end
    end

    -- adjusts the volume of the currently playing ambient track based on the specified value, as a percent
    function PLAYER:AmbientMusicVolume(vol)
        if IsValid(self.ambientMusicChannel) then
            self.ambientMusicChannel:SetVolume(vol / 100)
        end
    end
end

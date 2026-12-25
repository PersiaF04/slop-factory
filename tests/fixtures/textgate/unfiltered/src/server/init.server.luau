local remote = Instance.new("RemoteEvent")
remote.OnServerEvent:Connect(function(_player, note: string)
	remote:FireAllClients(note)
end)

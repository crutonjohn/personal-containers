#Spec: {
    app: #AppName
    semver?: bool
    channels: [...#Channels]
}

#Channels: {
    name: #ChannelName
    platforms: [...#Platforms]
    stable: bool
    tests: {
        enabled: bool
        type?:   =~"^(cli|web)$"
        // extra `docker run` args for the goss test, e.g. "--read-only -e FOO=bar"
        args?: string
    }
}

#AppName:     string & !="" & =~"^[a-zA-Z0-9_-]+$"
#ChannelName: string & !="" & =~"^[a-zA-Z0-9._-]+$"
#Platforms:   "linux/amd64" | "linux/arm64"

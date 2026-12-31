complete -c mzm-shell -f
complete -c mzm-shell -n __fish_use_subcommand -a "start restart stop doctor build blur config ipc help"
complete -c mzm-shell -n "__fish_seen_subcommand_from blur" -a "on off status"
complete -c mzm-shell -n "__fish_seen_subcommand_from config" -a "validate"
complete -c mzm-shell -n "__fish_seen_subcommand_from ipc" -a "toggleStart search toggleQuick toggleCenter toggleWifi toggleClipboard toggleSettings palette capture timer scene caffeine widgetsEdit record wallpapers wallpaperNext wallpaperPrev wallpaperRandom switcher switchLayout mediaPlayPause mediaPlay mediaPause mediaNext mediaPrevious mediaStop micMute toggleDnd toggleTheme volumeUp volumeDown volumeMute brightnessUp brightnessDown lock closeAll reload"

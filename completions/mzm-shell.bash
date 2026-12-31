# bash completion for mzm-shell
_mzm_shell() {
    local cur prev cmds ipc
    cur="${COMP_WORDS[COMP_CWORD]}"; prev="${COMP_WORDS[COMP_CWORD-1]}"
    cmds="start restart stop doctor build blur config ipc help"
    ipc="toggleStart search toggleQuick toggleCenter toggleWifi toggleClipboard toggleSettings palette capture timer scene caffeine widgetsEdit record wallpapers wallpaperNext wallpaperPrev wallpaperRandom switcher switchLayout mediaPlayPause mediaPlay mediaPause mediaNext mediaPrevious mediaStop micMute toggleDnd toggleTheme volumeUp volumeDown volumeMute brightnessUp brightnessDown lock closeAll reload"
    case "$prev" in
        ipc) COMPREPLY=( $(compgen -W "$ipc" -- "$cur") ) ;;
        blur) COMPREPLY=( $(compgen -W "on off status" -- "$cur") ) ;;
        config) COMPREPLY=( $(compgen -W "validate" -- "$cur") ) ;;
        *) COMPREPLY=( $(compgen -W "$cmds" -- "$cur") ) ;;
    esac
}
complete -F _mzm_shell mzm-shell

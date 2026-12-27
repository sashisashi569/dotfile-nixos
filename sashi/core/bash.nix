# Bash prompt showing a kaomoji face for the exit status of the previous
# command.  Every face is 8 ASCII columns wide -- "(" + 4 characters + ")< "
# or ")? " -- so a face or color change never shifts the rest of the line.
# Codes follow shell conventions: 128+N means terminated by signal N, and
# informational outcomes (2, 124, 130) get yellow instead of red.
{ ... }:

{
  programs.bash = {
    enable = true;

    initExtra = ''
      # Capture $? before anything else: any other command run in
      # PROMPT_COMMAND would overwrite it.
      __prompt_exit_code() {
        local code=$? face color
        case $code in
          0)     face="(*'-')< "; color=32 ;; # success
          1|126) face="( T_T)< ";   color=31 ;; # general error / not executable
          2)     face="(@'^')< ";   color=33 ;; # usage error
          127)   face="( '-')? ";   color=31 ;; # command not found
          124)   face="( o_o)? ";   color=33 ;; # timeout(1) expired
          130)   face="( >_<)< ";   color=33 ;; # SIGINT (Ctrl-C)
          137)   face="( x_x)< ";   color=31 ;; # SIGKILL / OOM killer
          139)   face="( @_@)< ";   color=31 ;; # SIGSEGV
          141)   face="( ~_~)< ";   color=31 ;; # SIGPIPE
          143)   face="( -_-)< ";   color=31 ;; # SIGTERM
          255)   face="( !_!)< ";   color=31 ;; # generic failure (e.g. ssh)
          *)     face="( T_T)< ";   color=31 ;;
        esac
        PS1="\[\033[''${color}m\]''${face}\[\033[00m\]\u@\h:\w\$ "
      }
      PROMPT_COMMAND=__prompt_exit_code
    '';
  };
}

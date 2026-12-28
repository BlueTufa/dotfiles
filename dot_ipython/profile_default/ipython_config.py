# In your IPython configuration file (usually located at ~/.ipython/profile_default/ipython_config.py)
c = get_config()

# Change the color scheme
c.TerminalInteractiveShell.colors = 'Linux'  # Options: 'NoColor', 'Linux', 'LightBG', 'Neutral'
c.PromptManager.in_template = r'[\w] \033[38;5;208m[In {count}]:\033[0m '
c.PromptManager.out_template = r'[\w] \033[38;5;82mOut[{count}]:\033[0m '
c.PromptManager.just_one_space = True

c.TerminalInteractiveShell.history_length = 100000
c.TerminalInteractiveShell.history_length = 100000

c.TerminalInteractiveShell.completer_use_jedi = True
c.InteractiveShellApp.autoindent = True

# Startup commands
c.InteractiveShellApp.exec_lines = [
    'import os, sys, pathlib, math, datetime'
]

c.AliasManager.user_aliases = [
    ('ll', 'eza -aa -g --long --header --git'),
    ('cat', 'bat --theme=ansi'),
    ('vi', 'nvim'),
    ('cal', 'cal')
]

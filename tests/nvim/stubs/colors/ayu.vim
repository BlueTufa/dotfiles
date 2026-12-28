" Minimal colorscheme stub so init.lua's `colorscheme ayu` succeeds
" without the real ayu-vim plugin installed.
let g:colors_name = 'ayu'
highlight clear
if exists('syntax_on')
  syntax reset
endif

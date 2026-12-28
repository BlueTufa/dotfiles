" Minimal vim-plug stub for nvim/tests/smoke.lua.
" Only defines the functions init.lua calls. plug#begin/plug#end do
" nothing and plug#() accepts every declaration without touching disk,
" so the config loads with no real plugins installed.
function! plug#begin(...) abort
endfunction

function! plug#end() abort
endfunction

function! plug#(repo, ...) abort
  return 1
endfunction

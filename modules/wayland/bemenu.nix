{ pkgs, ... }:
{
  stylix.targets.bemenu.enable = false;
  programs.bemenu = {
    enable = true;

    # plain left/right move the text cursor upstream; remap them to page
    # up/down (shift+left/right jumps to top/bottom) so paging through a
    # long list doesn't require holding up/down. Ctrl+V pastes the clipboard.
    package = pkgs.bemenu.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        sed -i \
          -e 's/BM_KEY_SHIFT ? BM_KEY_UP : BM_KEY_LEFT/BM_KEY_SHIFT ? BM_KEY_SHIFT_PAGE_UP : BM_KEY_PAGE_UP/' \
          -e 's/BM_KEY_SHIFT ? BM_KEY_DOWN : BM_KEY_RIGHT/BM_KEY_SHIFT ? BM_KEY_SHIFT_PAGE_DOWN : BM_KEY_PAGE_DOWN/' \
          -e 's/mods & MOD_CTRL ? BM_KEY_PAGE_DOWN/mods \& MOD_CTRL ? BM_KEY_PASTE_CLIPBOARD/' \
          lib/renderers/wayland/wayland.c
      '';
    });

    settings = {
      center = true;
      width-factor = 0.15;
      line-height = 30;
      border = 1;
      border-radius = 4;
      ignorecase = true;
      list = 15;
      prompt = "";
    };
  };
}

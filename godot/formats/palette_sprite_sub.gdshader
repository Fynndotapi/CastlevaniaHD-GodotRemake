// Indexed sprite, subtractive (exe sprite blend mode 2: RB_BLENDCONTROL 0x00010186 = dst - src x SRC_ALPHA, docs/EFFECTS.md "Blend modes").
shader_type canvas_item;
render_mode blend_sub;
#include "res://formats/palette_sprite.gdshaderinc"

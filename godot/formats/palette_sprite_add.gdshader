// Indexed sprite, additive (exe sprite blend mode 1: RB_BLENDCONTROL 0x00010106 = src x SRC_ALPHA + dst, docs/EFFECTS.md "Blend modes");
// also the fountain pedestal sparkle (dark base + cyan glint added onto the gold).
shader_type canvas_item;
render_mode blend_add;
#include "res://formats/palette_sprite.gdshaderinc"
